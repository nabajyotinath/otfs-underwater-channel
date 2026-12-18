clc;
clear all;
close all;

%% =====================================================================
%  SINGLE-INSTANT UNDERWATER CHANNEL (Bellhop) -> Excel sheet of arrivals
%  Water depth 50 m, Tx and Rx at 20 m, range 2 km, 15 kHz, fixed positions
%  =====================================================================


%% 1. Sound speed profile (Block 1, 1st coordinates)
% Latitude  = 11.51 N
% Longitude = 81.41 E

Depth_1 = [0.40	1.30	2.40	3.40	4.70	5.90	7.00	8.30	9.50	15.50	25.70	35.90	45.10	55.40	65.00	76.10	85.20	95.50	105.80	115.60	125.10	136.10	145.40	155.30	165.30	175.20	185.30	195.20	212.50	237.50	262.70	288.00	314.10	337.30	362.60	388.10	413.30	438.10	462.60	487.80	513.20	537.80	562.60	588.90	612.80	638.00	663.10	687.90	712.70	738.00	762.80	787.80	812.90	837.80	862.70	889.00	912.60	938.00	962.90	988.10	1013.30	1038.10	1062.90	1087.80	1112.60	1137.80	1163.20	1188.30	1213.10	1238.20	1263.70	1287.80	1312.60	1337.70	1362.90	1387.70	1412.50	1437.70	1462.50	1487.50	1512.80	1538.10	1564.20	1587.80	1612.80	1637.70	1662.70	1687.50	1712.50	1737.70	1763.00	1788.10	1812.70	1837.70	1862.80	1887.60	1912.80	1938.20	1963.40	1978.90];

Speed_1 = [1664.21	1664.22	1664.25	1664.32	1664.32	1664.39	1664.45	1664.51	1664.49	1664.86	1665.42	1666.06	1667.11	1648.31	1625.65	1604.13	1592.10	1576.78	1569.73	1565.33	1559.92	1555.88	1553.41	1550.23	1546.04	1543.45	1542.09	1540.65	1539.16	1537.86	1536.83	1535.32	1534.20	1533.25	1533.40	1533.39	1533.45	1533.12	1533.44	1534.03	1534.40	1534.81	1535.45	1535.37	1535.30	1535.73	1536.16	1536.75	1537.37	1537.68	1538.34	1538.94	1539.44	1539.96	1540.38	1540.69	1541.27	1542.01	1542.64	1543.40	1544.32	1545.02	1545.78	1546.57	1547.45	1548.29	1549.28	1550.18	1551.02	1551.97	1552.99	1553.90	1554.95	1556.05	1556.96	1557.88	1558.89	1559.89	1560.78	1561.74	1562.76	1563.79	1564.82	1565.69	1566.66	1567.54	1568.40	1569.24	1570.28	1571.40	1572.39	1573.49	1574.56	1575.58	1576.70	1577.82	1578.98	1580.01	1581.15	1581.89];

ssp.depths = Depth_1;
ssp.speeds = Speed_1;


%% 2. Run name (change only this line for each run)
% Run 1 (flat surface)  : 'single_20m_20m_2km_flat'  with pars.use_altimetry = false
% Run 2 (rough surface) : 'single_20m_20m_2km_ws10'  with pars.use_altimetry = true
run_name = 'single_20m_20m_2km_flat';

folder = '/home/user/Desktop/channel_model/NEW_Analysis/Single_instant/';
if ~exist(folder, 'dir')
    mkdir(folder);              % make the folder if it does not exist
end


%% 3. Positions (fixed, no randomising)
SRC     = 20;                   % source depth (m)
RX      = 20;                   % receiver depth (m)
range_m = 2000;                 % Tx-Rx distance (m)

no_of_position = 1;             % one instant
src_position = [0, SRC];        % [x (m), depth (m)]
rxs_position = [range_m, RX];   % [x (m), depth (m)]


%% 4. Basic settings
water_depth = 50;               % (m)
centre_freq = 15e3;             % (Hz)
bandwidth   = 4e3;              % (Hz)


%% 5. Bellhop settings
pars.freq        = centre_freq;
pars.simtype     = 'arr';
pars.title       = 'Single instant channel';
pars.regulargrid = false;
pars.thorpabsorb = false;
pars.filename    = ['/home/user/Desktop/channel_model/' run_name];

% Sound speed profile, cut to the water depth
num_ssp_points   = 1000;
pars.maxdepth    = water_depth;
pars.depths      = linspace(0, pars.maxdepth, num_ssp_points);
pars.soundspeeds = interp1(ssp.depths, ssp.speeds, pars.depths, "pchip");
mean_speed       = mean(pars.soundspeeds);

% Surface: false = flat, true = rough (PM spectrum)
pars.use_altimetry   = false;
pars.wave_resolution = 5;       % (m)
pars.wind_speed      = 10;      % (m/s), used only when rough

% Bottom: false = flat, true = random hills
pars.use_bathymetry  = false;
pars.hill_length     = 200;     % (m), used only when hills are on
pars.max_hill_height = 5;       % (m), used only when hills are on

% Beams
pars.numrays       = 20000;
pars.minangle      = -80;
pars.maxangle      = 80;
pars.gaussianbeams = true;
pars.raystepsize   = 0;


%% 6. Storage
% Binned outputs (same as your earlier code)
a_pcoord1     = zeros(10000,50);   % tap amplitudes
tau_pcoord1   = zeros(10000,50);   % tap delays
Angle_pcoord1 = zeros(10000,50);   % NOTE: this stores PHASE, not angle
ctapscoord1   = zeros(10000,1);    % number of taps

% Big table for the Excel sheet: one row = one arrival
ALL = zeros(200000, 12);           % plenty of empty rows (unused ones removed at the end)
row = 0;                           % counts how many rows are filled


%% 7. Main loop
m = 0;
for s = 1:no_of_position
    tic
    pars.sourcedepths = src_position(s,2);

    for r = 1:no_of_position
        m = m + 1;
        pars.rxdepths = rxs_position(r,2);
        pars.rxranges = sqrt((rxs_position(r,2)-src_position(s,2))^2 + ...
                             (rxs_position(r,1)-src_position(s,1))^2);
        pars.maxrange = pars.rxranges;

        % Make surface and bottom files, then run Bellhop
        if pars.use_altimetry
            create_sea_surface_file(pars);
        end
        if pars.use_bathymetry
            create_rand_bty_file(pars);
        end
        create_bellhop_env_file(pars);
        bellhop(pars.filename);

        %% Read the .arr file
        fid = fopen([pars.filename '.arr'], 'r');

        for k = 1:6
            fgets(fid);                 % skip the 6 header lines
        end
        line = fgets(fid);              % 7th line = number of arrivals
        num_echoes = str2num(line);

        array1 = zeros(1,num_echoes);   % amplitude
        array2 = zeros(1,num_echoes);   % phase (rad)
        array3 = zeros(1,num_echoes);   % delay (s)
        array4 = zeros(1,num_echoes);   % distance (m)
        array5 = zeros(1,num_echoes);   % surface bounces
        array6 = zeros(1,num_echoes);   % bottom bounces

        for n = 1:num_echoes
            line = fgets(fid);          % read one arrival
            vals = str2num(line);       % 8 numbers in this line

            array1(n) = vals(1);
            array2(n) = deg2rad(vals(2));
            array3(n) = vals(3);
            array4(n) = mean_speed * vals(3);
            array5(n) = vals(7);
            array6(n) = vals(8);

            % One row of the big table for this arrival
            row = row + 1;
            ALL(row,1)  = m;                   % realisation number
            ALL(row,2)  = pars.sourcedepths;   % source depth (m)
            ALL(row,3)  = pars.rxdepths;       % receiver depth (m)
            ALL(row,4)  = pars.rxranges;       % range (m)
            ALL(row,5)  = n;                   % arrival number
            ALL(row,6)  = vals(1);             % amplitude
            ALL(row,7)  = vals(2);             % phase (deg)
            ALL(row,8)  = vals(3);             % delay (s)
            ALL(row,9)  = vals(5);             % departure angle (deg)
            ALL(row,10) = vals(6);             % arrival angle (deg)
            ALL(row,11) = vals(7);             % surface bounces
            ALL(row,12) = vals(8);             % bottom bounces
        end

        fclose(fid);                    % close the file after reading

        %% 98% power + clustering (same as your earlier code)
        [sorted_ampl, ind] = sort(array1, 'descend');
        power_cumsum = cumsum(sorted_ampl.^2);
        if isempty(power_cumsum) || power_cumsum(end) <= 0
            continue;                   % no valid arrivals
        end
        num_strongest_echoes = find(power_cumsum./power_cumsum(end) >= 0.98, 1, 'first');
        com_implz_amp   = array1(ind(1:num_strongest_echoes));
        com_implz_phase = array2(ind(1:num_strongest_echoes));
        com_implz_delay = array3(ind(1:num_strongest_echoes));

        com_implz_delay_rnd2 = round(com_implz_delay,4);
        delays_cluster = unique(com_implz_delay_rnd2);
        clusteramplitudes = zeros(1, length(delays_cluster));
        for i = 1:length(delays_cluster)
            indices = find(com_implz_delay_rnd2 == delays_cluster(i));
            clusteramplitudes(i) = sum(com_implz_amp(indices));
        end
        clusterphase = grpstats(com_implz_phase, com_implz_delay_rnd2)';

        a_pcoord1(m,1:length(clusteramplitudes)) = clusteramplitudes;
        tau_pcoord1(m,1:length(delays_cluster))  = delays_cluster;
        Angle_pcoord1(m,1:length(clusterphase))  = clusterphase;
        ctapscoord1(m,1) = length(clusterphase);
    end
    toc
end


%% 8. Save the binned outputs (.mat)
save([folder 'amplitude_' run_name '.mat'], 'a_pcoord1');
save([folder 'tau_'       run_name '.mat'], 'tau_pcoord1');
save([folder 'phase_'     run_name '.mat'], 'Angle_pcoord1');
save([folder 'ctaps_'     run_name '.mat'], 'ctapscoord1');


%% 9. Save all arrivals to Excel
ALL = ALL(1:row, :);                % keep only the filled rows

headers = {'Realisation', 'SourceDepth_m', 'ReceiverDepth_m', 'Range_m', ...
           'ArrivalNo', 'Amplitude', 'Phase_deg', 'Delay_s', ...
           'DepartureAngle_deg', 'ArrivalAngle_deg', ...
           'SurfaceBounces', 'BottomBounces'};

T = array2table(ALL, 'VariableNames', headers);    % numbers + column names
writetable(T, [folder 'arrivals_' run_name '.xlsx']);

disp(['Done. Arrivals saved: ' num2str(row)]);
