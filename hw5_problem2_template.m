% 2026 EECS 800 hw5 problem 2 f-k migration SAR processor on ERS satellite
% data
%
% Runs your hw5 problem 1 f-k migration SAR processor on raw data from the
% C-band radar on the ERS (European Remote Sensing) satellite. The raw data
% file is raw_ers_hw3.mat, the same file as in hw3 problem 3. It has the
% sys, img, raw, and target structures that hw3_problem1.m saves, except
% for the three parameters of section 3. Download it from
% https://data.openpolarradar.org/data/temp/paden/SAR/raw_ers_hw3.mat
% (the homework handout has the sign-in for the site) and put it in your
% my_temp_dir folder.
%
% Credit: the ERS raw data and the radar parameters were provided by Howard
% Zebker of Stanford University. They are from homework 3 and homework 4 of
% his course GP265/EE355 "Imaging Radar and Applications". The same credit
% is in sys.credit of the raw data file.
%
% What to do
% 1. Sections 1, 2, and 13 are given. They have the names of the ERS raw
% data file and of the output file.
% 2. Section 3: paste section 3 of your own hw3_problem3.m where noted. It
% defines sys.vel, img.sigma_x, and raw.x, which are not in the raw data
% file.
% 3. Sections 4 to 12: paste the code from your own hw5_problem1.m where
% noted. No other change is needed.
% 4. Section 14: paste section 15 of your own hw3_problem3.m where noted.
% It makes the multilooked SAR image that is plotted in figure 6. The
% single look image in figure 3 is hard to read.
%
% There is no check function for this problem. There are no point targets
% in these data, so the range-cut and along-track-cut plots for each target
% (section 13 of hw5_problem1.m) are left out.
%
% Differences from the simulated data of hw3 problem 1
% * The satellite flies a curved orbit over a curved earth. The SAR
% processor assumes a straight and level flight path over a flat earth so
% sys.vel must be the effective velocity, which is not the platform
% velocity, and sys.altitude is not the orbit altitude:
% sys.altitude/cos(sys.inc_angle) is the range to the middle of the swath.
% * The SAR processor assumes that the Doppler centroid is zero (the
% antenna beam points broadside). The ERS antenna beam is squinted. The
% Doppler spectrum of the raw data in the file was shifted so that it is
% centered on zero. The SAR image is then formed in the beam-center
% geometry: each target is imaged at the along-track position where the
% center of the beam passes over it rather than at its closest approach
% (zero Doppler) position.
% * The raw data are single precision to halve the size of the file.
% * The full scene has 4903 time-samples and 10100 range lines. The Stolt
% interpolation loop takes several minutes and the SAR processor needs
% about 16 GB of memory.
%
% Slow-time (SAR) coordinate system
% * x is along-track (assumed straight and level flight path)
% * z is elevation projected on the plane that is orthogonal to the
% along-track (points to the zenith for straight and level flight paths)
% * y completes the right handed coordinate system (so points left)
% * [x,y,z].' origin is at the image/scene center (aka image reference
% point) so that [x,y,z] points from the image/scene center to the radar
% positions
% * eta is slow-time axis and should be aligned with the x-axis. Origin at
% scene center.
%
% Fast-time coordinate system
% * time is fast-time axis with its origin as the center of the transmit
% pulse when it is transmitted
% * range is the fast-time range axis and should be aligned with the time
% axis with origin at the radar's position
%
% Units
% * Always use SI units
% * Exceptions are allowed, but variable names storing non-SI units should
% end in the unit type (e.g. "_deg" if not using radians)

%% 1. Setup

clear

my_path_dir = 'C:\git\eecs800\'; % Update this if needed
my_temp_dir = 'C:\Temp\eecs800_sar_rds\'; % Update this if needed

path(pathdef)
addpath(fullfile(my_path_dir));
addpath(fullfile(my_path_dir,'eecs800helper'));

if ~exist(my_temp_dir,'dir')
  mkdir(my_temp_dir);
end

physical_constants; % Loads c, Boltzmann's constant, e0, u0, etc.

% pc_window_fh: Pulse compression frequency-domain window function handle
pc_window_fh = @(freq_norm) tukeywin_cont(freq_norm,0);

% sar_window_fh: SAR processing wavenumber-domain window function handle
sar_window_fh = @(kx_norm) tukeywin_cont(kx_norm,0);

%% 2. Load raw data parameters

fn_sys = fullfile(my_temp_dir,'raw_ers_hw3.mat');
load(fn_sys); % Loads sys, img, raw, and target
sys.path_dir = my_path_dir;
sys.temp_dir = my_temp_dir;

%% 3. Define the parameters that are not in the raw data file

% =========================================================================
% PASTE all of section 3 of your hw3_problem3.m here (everything after the
% section heading).
% =========================================================================

% =========================================================================
% PASTE sections 3 to 11 of your hw5_problem1.m here: everything from the
% section heading "3. SAR Processor Setup" to the end of the section "11.
% Plot time-space and freq-kx image". Then add one to the number in each
% pasted section heading so that the pasted sections are numbered 4 to 12.
% No other change is needed.
% =========================================================================

%% 13. Save SAR image

fn_raw = fullfile(sys.temp_dir,'sar_ers_hw5_problem2.mat');
save(fn_raw,'sar','sys','img','-v7.3','-nocompression');

%% 14. Multilooked SAR image plot in figure 6

% =========================================================================
% PASTE all of section 15 of your hw3_problem3.m here (everything after the
% section heading).
% =========================================================================
