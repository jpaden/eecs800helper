% 2026 EECS 800 hw3 problem 3 range doppler algorithm (RDA) SAR processor
% on ERS satellite data
%
% Runs your hw3 problem 2 range doppler algorithm (RDA) SAR processor on
% raw data from the C-band radar on the ERS (European Remote Sensing)
% satellite. The raw data file is raw_ers_hw3.mat. It has the sys, img,
% raw, and target structures that hw3_problem1.m saves, except for the
% three parameters of section 3. Download it from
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
% 1. Sections 1, 2, and 14 are given. They have the names of the ERS raw
% data file and of the output file.
% 2. Section 3: sys.vel, img.sigma_x, and raw.x are not in the raw data
% file. Calculate them from the radar parameters that are in sys and img.
% The helper scripts sys_ers_hw3.m and img_ers_hw3.m show how the
% parameters that are in the file were found.
% 3. Sections 4 to 13: paste the code from your own hw3_problem2.m where
% noted. No other change is needed.
% 4. Section 15: make the multilooked SAR image that is plotted in
% figure 6. The single look image in figure 4 is hard to read.
%
% There is no check function for this problem. There are no point targets
% in these data, so the range-cut and along-track-cut plots for each target
% (section 14 of hw3_problem2.m) are left out.
%
% Differences from the simulated data of problem 1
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
% * The full scene has 4903 time-samples and 10100 range lines. The RCMC
% loop takes several minutes.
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

% altitude_orbit: altitude of the platform above the spherical earth (m).
% Use the triangle formed by the center of the earth, the platform, and
% the middle of the swath. The side from the center of the earth to the
% middle of the swath is sys.earth_radius, the side from the platform to
% the middle of the swath is sys.r_ref, and the angle at the platform is
% the look angle sys.look_angle.
% HERE

% sys.vel: effective velocity (m/s). This is the velocity that makes the
% straight flight path range equation, R(eta) = sqrt(R0^2 + vel^2*eta^2),
% match the curved orbit. Find it from the platform velocity
% sys.vel_platform, sys.earth_radius, and altitude_orbit.
% HERE

% img.sigma_x: desired along-track resolution (m) when the fraction
% img.beamwidth_fraction of the along-track beamwidth of the antenna of
% length sys.antenna_length is processed
% HERE

% raw.x: Radar's x-position or along-track position for the raw data.
% Should be a row-vector with one position for each range line (column) of
% raw.data. The spacing is the distance that the radar travels from one
% pulse to the next at the velocity sys.vel (the pulse repetition
% frequency is sys.f_prf). The origin should be the image/scene center so
% that raw.x has a sample at x == 0.
% HERE

% =========================================================================
% PASTE sections 3 to 12 of your hw3_problem2.m here: everything from the
% section heading "3. SAR Processor Setup" to the end of the section "12.
% Plot time-space and freq-kx image". Then add one to the number in each
% pasted section heading so that the pasted sections are numbered 4 to 13.
% No other change is needed.
% =========================================================================

%% 14. Save SAR image

fn_raw = fullfile(sys.temp_dir,'sar_ers_hw3_problem3.mat');
save(fn_raw,'sar','sys','img','-v7.3','-nocompression');

%% 15. Multilooked SAR image plot in figure 6

% The single look SAR image is hard to read: it has speckle, its
% pixels are far from square on the ground, and its color scale is set by
% a few very bright targets. Here the power of neighboring pixels is
% averaged (multilooking), which reduces the speckle, and the image is
% plotted in gray with color limits around its median power.

% Nlooks_r: number of range bins that are averaged for each pixel of the
% multilooked image
Nlooks_r = 2;

% Nlooks_x: number of range lines that are averaged for each pixel of the
% multilooked image. With Nlooks_r = 2 and Nlooks_x = 9 the pixels of the
% multilooked image are about square on the ground.
Nlooks_x = 9;

% Nr_ml: number of range bins (rows) of the multilooked image. The range
% bins left over at the end that do not fill a pixel are not used.
% HERE

% Nx_ml: number of range lines (columns) of the multilooked image. The
% range lines left over at the end that do not fill a pixel are not used.
% HERE

% power_ml: multilooked SAR image, Nr_ml by Nx_ml. Each pixel is the
% average of the power abs(sar.data_img).^2 over a block of Nlooks_r range
% bins by Nlooks_x range lines. The blocks do not overlap. One way: reshape
% the power to Nlooks_r by Nr_ml by Nlooks_x by Nx_ml and take the mean
% over the first and the third dimension.
% HERE

% range_ml: range (m) from the radar to the center of each range bin of
% the multilooked image, Nr_ml by 1. It is the average of the ranges
% c/2*sar.time_img of the range bins of each block.
% HERE

% x_ml: along-track position (m) of the center of each range line of the
% multilooked image, 1 by Nx_ml. It is the average of the positions
% sar.x_img of the range lines of each block.
% HERE

if exist('power_ml','var') && exist('range_ml','var') && exist('x_ml','var')
  % power_median_dB: median power of the multilooked image (dB). The color
  % limits are set relative to the median so that a few very bright
  % targets do not set the color scale.
  power_median_dB = 10*log10(median(power_ml(:)));

  % The image is plotted with range on the x-axis so that it fills a wide
  % figure. The data aspect ratio makes each pixel square in the figure.
  h_fig = figure(6); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(range_ml/1e3,x_ml/1e3,10*log10(power_ml.'));
  colormap(gray);
  caxis(power_median_dB + [-10 10]);
  set(gca,'DataAspectRatio',[range_ml(2)-range_ml(1) x_ml(2)-x_ml(1) 1]);
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Relative power (dB)');
  title(sprintf('Multilooked SAR image (%d range by %d along-track looks)',Nlooks_r,Nlooks_x));
  xlabel('Range (km)');
  ylabel('Along-track position (km)');
end
