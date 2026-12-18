%% Step 1: Load the arrivals of one instant
T = readtable('arrivals_single_20m_20m_2km_flat.xlsx');

amp   = T.Amplitude;              % amplitude
phase = T.Phase_deg;              % phase (deg)
delay = T.Delay_s;                % delay (s)
thT   = T.DepartureAngle_deg;     % departure angle (deg)
thR   = T.ArrivalAngle_deg;       % arrival angle (deg)
nTop  = T.SurfaceBounces;         % surface bounces

% Keep arrivals within 40 dB of the strongest
keep  = amp >= max(amp)/100;      % 40 dB = 100 times weaker in amplitude
amp   = amp(keep);
phase = phase(keep);
delay = delay(keep);
thT   = thT(keep);
thR   = thR(keep);
nTop  = nTop(keep);

% Complex gain and relative delay
h   = amp .* exp(1j*phase*pi/180);    % gain with phase
tau = delay - min(delay);             % delay from first kept arrival (s)

format short g
disp([amp, tau*1e3, thT, thR, nTop])  % tau shown in ms


%% Plot amplitude vs delay
isSurf = (nTop > 0);          % true = surface-reflected, false = direct

figure
stem(tau(~isSurf)*1e3, 20*log10(amp(~isSurf)), 'filled', 'BaseValue', -120)
hold on
stem(tau(isSurf)*1e3,  20*log10(amp(isSurf)),  'filled', 'BaseValue', -120)
hold off

xlabel('Delay after first arrival (ms)')
ylabel('Amplitude (dB)')
title('Channel impulse response - flat surface')
legend('Direct path', 'Surface-reflected path')
grid on

%% Step 2: Doppler of each arrival

% --- Parameters ---
c  = 1665;        % sound speed (m/s), same profile as Bellhop
fc = 15e3;        % carrier frequency (Hz)

v_td = 0.1;       % Tx drift speed (m/s)
v_rd = 0.1;       % Rx drift speed (m/s)
v_tv = 1.0;       % Tx AUV speed (m/s)
U    = 0;         % wind speed (m/s): 0 for this flat run, 10 for the rough run

aT = deg2rad(thT);    % departure angles (rad)
aR = deg2rad(thR);    % arrival angles (rad)

% --- (a) Drift: one direction for Tx, one for Rx ---
th_td = -pi + 2*pi*rand;
th_rd = -pi + 2*pi*rand;
a_d = ( v_td*cos(aT - th_td) - v_rd*cos(aR - th_rd) ) / c;

% --- (b) AUV on Tx: what is left after removing the strongest path ---
p0    = find(amp == max(amp));      % number of the strongest arrival
th_tv = -pi + 2*pi*rand;            % AUV heading
a_v = v_tv/c * ( cos(aT - th_tv) - cos(aT(p0) - th_tv) );

% --- (c) Surface waves ---
if U == 0
    v_w = 0;                        % flat surface: it does not move
else
    g   = 9.81;
    A_w = 0.105*U^2/g;              % wave amplitude (m)
    f_w = 0.877*g/(2*pi*U);         % wave frequency (Hz)
    v_w = 2*pi*f_w*A_w;             % surface up/down speed (m/s)
end

c_surf = 1664.2;                         % sound speed at surface (m/s)
c_T    = 1665.1;                         % sound speed at Tx depth 20 m (m/s)
aS = acos( cos(aT) * c_surf / c_T );     % angle where the ray hits the surface (Snell)

a_s = zeros(size(amp));
for p = 1:length(amp)
    psi    = -pi + 2*pi*rand(1, nTop(p));    % one wave phase per bounce
    a_s(p) = 2*v_w*sin(aS(p))/c * sum(sin(psi));
end

% --- Total ---
a_p  = a_d + a_v + a_s;     % Doppler factor of each arrival
nu_p = a_p * fc;            % Doppler shift of each arrival (Hz)

format short g
disp([tau*1e3, nu_p])       % delay (ms) and Doppler (Hz)


%% Step 3: Delay and Doppler in grid steps
B = 4000;             % bandwidth (Hz)
M = 128;              % number of delay bins
N = 32;               % number of Doppler bins

dtau = 1/B;           % delay step   = 250 us
T    = M/B;           % slot length  = 32 ms
dnu  = 1/(N*T);       % Doppler step = about 0.977 Hz

l = tau  / dtau;      % delay in grid steps
k = nu_p / dnu;       % Doppler in grid steps

disp([l, k])

%% Step 4: Pass a test signal through the channel
MN = M*N;                       % samples in one frame (4096)
n  = (0:MN-1)';                 % sample numbers 0, 1, ..., MN-1

l_int = round(l);               % first version: delay rounded to whole samples

s = zeros(MN,1);
s(1) = 1;                       % test signal: one single pulse at sample 0

r = zeros(MN,1);                % received signal, starts empty
for i = 1:length(h)
    delayed    = circshift(s, l_int(i));                  % delay by l samples (with wrap-around)
    phase_turn = exp(1j*2*pi*k(i)*(n - l_int(i))/MN);     % Doppler: turning phase
    r = r + h(i) * phase_turn .* delayed;                 % add this path
end

disp(abs(r(1:8)))               % size of the first 8 received samples

%% Step 4b: See the Doppler
s2 = ones(MN,1);                % test signal: constant = a tone at 0 Hz

r2 = zeros(MN,1);
for i = 1:length(h)
    delayed    = circshift(s2, l_int(i));
    phase_turn = exp(1j*2*pi*k(i)*(n - l_int(i))/MN);
    r2 = r2 + h(i) * phase_turn .* delayed;
end

R2   = abs(fftshift(fft(r2)));  % spectrum, with 0 Hz in the middle
bins = (-MN/2 : MN/2-1)';       % frequency bin numbers

figure
stem(bins, R2, 'filled')
xlim([-5 5])
xlabel('Frequency bin (1 bin = 0.977 Hz)')
ylabel('Magnitude')
title('Received spectrum: the 0 Hz tone is shifted by Doppler')
grid on

%% Build the channel matrix H
H = sparse(MN, MN);                                   % empty MN x MN matrix

for i = 1:length(h)
    Pi_l    = circshift(speye(MN), l_int(i));         % delay matrix: shift by l
    Delta_k = sparse(1:MN, 1:MN, exp(1j*2*pi*k(i)*n/MN));   % Doppler matrix: diagonal phases
    H = H + h(i) * Pi_l * Delta_k;                    % add this path
end

% Check: H*s must give the same result as the loop
disp(max(abs(H*s - r)))       % should be about 0

figure
spy(H)

figure
spy(H(1:20, 1:20))              % top-left corner: the two lines
title('Top-left corner of H')

figure
spy(H(1:8, end-7:end))          % top-right corner: the wrap-around
title('Top-right corner of H')