% 2026 EECS 800 hw9 problem 1 InSAR simulator
%
% Simulates the data for an end to end InSAR processing. No SAR processing
% is done: the focused single look complex (SLC) images of a primary pass
% and a secondary pass are simulated as complex Gaussian random processes
% and the interferometric phase is generated using a random topographic map
% which is also a Gaussian random process. The secondary pass has a
% baseline error that is unknown to the processing so a nominal "measured"
% baseline will be saved that has the error and a "true" baseline will be
% saved without the error. The two images are saved to a file together with
% the radar parameters, four ground control points, the processing
% parameters of this data set, and the ground truth.
%
% hw9_problem2 loads the file and does the InSAR processing.
%
% Geometry
% * x is along-track and points in the direction that the radar flies, y is
% cross-track (ground range) and always points toward the swath (is always
% positive) and can be interpreted as left or right looking, and z is up.
% The look angle theta, measured from nadir, is positive toward the swath.
% A flat earth is z = 0. The primary pass is at y = 0. The start of the
% trajectory is at x = 0.
% * NOTE: this (x,y,z) is a left-handed coordinate system when
% right-looking and a right-handed coordinate system when interpreted as
% left-looking. When interpreted as right-looking, it deviates from our
% normal SAR coordinate system, which is right-handed: x along-track, y to
% the left, and z up, with a positive elevation angle (measured from nadir)
% looking to the right, which is toward -y. Nothing in this homework uses a
% right-hand rule (there are no cross products), so only the meaning of the
% sign of y is different and is why the code works for left or right
% looking interpretations.
% * The primary pass flies a perfect straight line at (y,z) = (0,H).
% * The secondary pass flies at (y,z) = (By,H+Bz) plus a baseline error
% that changes linearly along the SAR aperture (x). The baseline error has
% an along-track (x), a cross-track (y), and a vertical (z) component. The
% processing only knows the nominal baseline (By,Bz). The baseline error
% and the topography are used to simulate the images but they are unknown
% to the processing.
% * A SAR image is focused to zero Doppler: a scatterer is imaged in the
% range line where the pass is closest to it. The secondary pass is not
% parallel to the primary pass, so a scatterer is in a different range line
% (column) and in a different range bin (row) of the secondary image.
% * theta is the look angle measured from nadir. For a flat earth it is also
% the incidence angle.
% * r is the range from the primary pass to a pixel and r2 is the range from
% the secondary pass to the same pixel.
% * The baseline component parallel to the line of sight is
% B_par = By*sin(theta) - Bz*cos(theta) and r2 is approximately r - B_par.
% The baseline component perpendicular to the line of sight is B_perp =
% By*cos(theta) + Bz*sin(theta).
%
% Image coordinate system
% * rows are the first dimension of the image matrix (range). The simulated
% images have Nt rows.
% * columns are the second dimension of the image matrix (along-track, one
% column per range line). The simulated images have Nx columns.
%
% Phase
% * The interferogram is conj(primary) .* secondary so the absolute phase is
% -4*pi/lambda_fc*(r2 - r).
% * All phases are in radians.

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

% Seed the random number generator so that the results are the same every
% time the script is run. All random matrices must be the exact size
% specified and created in the order specified so that the results can be
% checked.
rng(0);

%% 2. Radar, baseline, and scene parameters

% H: height of the primary pass above the flat earth (m)
H = 100;

% Re: radius of the earth that is used by the processing in hw9_problem2
% (m). Inf is a flat earth, which is correct for this low altitude
% simulation. The processing is written so that it also works for a
% satellite SAR with a spherical earth (Re = 6378e3).
Re = Inf;

% elev0_deg: look angle at the near edge of the swath (deg)
elev0_deg = 35;

% elev1_deg: look angle at the far edge of the swath (deg)
elev1_deg = 55;

% elevc_deg: look angle at the center of the swath (deg)
elevc_deg = 45;

% BW: transmit bandwidth (Hz)
BW = 1e9;

% fc: center frequency (Hz)
fc = 9.6e9;

% fs: sampling frequency (Hz), 25% oversampling of the bandwidth
fs = BW*1.25;

% SNR_dB: average signal to noise ratio of each SLC image (dB)
SNR_dB = 10;

% Bx: nominal along-track (x) baseline (m). Position of the secondary pass
% relative to the primary pass for the same range line.
Bx = 0;

% By: nominal cross-track (y) baseline (m). Position of the secondary pass
% relative to the primary pass.
By = 1;

% Bz: nominal vertical (z) baseline (m)
Bz = 0;

% Bx_err_lambda: along-track baseline error of the secondary pass at the
% [start end] of the SAR aperture (wavelengths)
Bx_err_lambda = [8 -12];

% By_err_lambda: cross-track baseline error of the secondary pass at the
% [start end] of the SAR aperture (wavelengths)
By_err_lambda = [1.5 -3];

% Bz_err_lambda: vertical baseline error of the secondary pass at the
% [start end] of the SAR aperture (wavelengths)
Bz_err_lambda = [0.25 1.2];

% B_err_max_lambda: largest baseline error that the baseline estimation in
% hw9_problem2 searches for in each of its unknowns (wavelengths)
B_err_max_lambda = 5;

% elev0_map_deg: look angle at the near edge of the topographic map (deg).
% The map is wider than the swath so that the heights at the radar range
% bins are never extrapolated.
elev0_map_deg = 30;

% elev1_map_deg: look angle at the far edge of the topographic map (deg)
elev1_map_deg = 60;

% lambda_fc: wavelength at the center frequency (m)
lambda_fc = c / fc;

% sigma_r: range resolution (m)
sigma_r = c / (2*BW);

% dr: range bin spacing (m)
dr = c / (2*fs);

% dx: along-track spacing of the range lines (m), set equal to the range
% resolution
dx = sigma_r;

% r0: slant range to the near edge of the swath for a flat earth (m)
r0 = H / cosd(elev0_deg);

% r1: slant range to the far edge of the swath for a flat earth (m)
r1 = H / cosd(elev1_deg);

% rc: slant range to the center of the swath for a flat earth (m)
rc = H / cosd(elevc_deg);

% Nt: number of range bins (rows) in the simulated SLC images. Use the round
% function on the number of range bins between r0 and r1.
Nt = round((r1-r0)/dr);

% Nx: number of range lines (columns) in the simulated SLC images. Set equal
% to the number of range bins.
Nx = Nt;

% r_img: range from the primary pass to each row of the simulated SLC images
% (m). Nt by 1 column vector that starts at r0 with a spacing of dr.
r_img = r0 + dr*(0:Nt-1).';

% x_img: along-track position of each column of the simulated SLC images
% (m). 1 by Nx row vector that starts at 0 with a spacing of dx.
x_img = dx*(0:Nx-1);

%% 3. Critical baseline and height of ambiguity

% B_perp_crit: critical perpendicular baseline as measured at the center of
% the swath for a flat earth and a repeat pass system (m). At this baseline
% the flat earth phase changes by one cycle across one range resolution
% cell and the two images are completely decorrelated.
% HERE

% By_crit: critical cross-track baseline at the center of the swath (m).
% This is the largest horizontal baseline (Bz = 0) such that the
% perpendicular component is equal to B_perp_crit.
% HERE

% B_perp: perpendicular component of the nominal baseline at the center of
% the swath (m). Answer this for the general case where By and Bz are not
% necessarily zero. Remember that By points toward the swath, Bz points up,
% and a positive look angle is toward the swath -- this is the information
% you need to determine the signs for how By and Bz contribute to B_perp.
% Also see the InSAR slide "Interferometric Phase in Spatial Domain from
% Geometry" for how B, Bperp, Bparallel, By, and Bz are related.
% HERE

% h_amb: height of ambiguity at the center of the swath (m). This is the
% change in height that changes the interferometric phase by one cycle.
% HERE

if exist('B_perp_crit','var') && exist('By_crit','var') && exist('B_perp','var') && exist('h_amb','var')
  fprintf('Critical baseline: %.2f m perpendicular, %.2f m cross-track\n', ...
    B_perp_crit, By_crit);
  fprintf('Nominal perpendicular baseline %.3f m, height of ambiguity %.2f m\n', ...
    B_perp, h_amb);
end

%% 4. Topographic map in figure 1

% dy_map: cross-track spacing of the topographic map (m)
dy_map = 0.1;

% y_map: cross-track position of each row of the topographic map (m). Column
% vector that covers the look angles elev0_map_deg to elev1_map_deg for a
% flat earth with a spacing of dy_map. Use the tand function and the colon
% operator.
y_map = (H*tand(elev0_map_deg) : dy_map : H*tand(elev1_map_deg)).';

% Ny: number of rows in the topographic map
Ny = length(y_map);

% hill_std: standard deviation of the hills (m)
hill_std = 1.5;

% hill_len: length of the low pass filter for the hills in each dimension
% (m). The long filter makes the smooth hills.
hill_len = 50;

% rough_std: standard deviation of the small scale roughness (m)
rough_std = 0.02;

% rough_len: length of the low pass filter for the small scale roughness in
% each dimension (m)
rough_len = 2;

% Nf_hill_y: size parameter of the low pass filter for the hills in the
% cross-track dimension. Same as Nf_signal in hw8_problem2 but the map
% spacing is different in each dimension. Always even.
Nf_hill_y = 2*round(hill_len/dy_map/2);

% Nf_hill_x: size parameter of the low pass filter for the hills in the
% along-track dimension. Always even.
Nf_hill_x = 2*round(hill_len/dx/2);

% hill_white: white Gaussian random matrix of size Ny+2*Nf_hill_y by
% Nx+2*Nf_hill_x with zero mean and a standard deviation of hill_std. Use a
% single call to the randn function and multiply it by hill_std.
hill_white = hill_std*randn(Ny+2*Nf_hill_y,Nx+2*Nf_hill_x);

% Hfilt_hill: 2D Hanning low pass filter (Nf_hill_y+1 by Nf_hill_x+1). Same
% as Hfilt_signal in hw8_problem2 (use the hanning function twice and
% normalize) but the two windows have different lengths.
Hfilt_hill = hanning(Nf_hill_y+1) * hanning(Nf_hill_x+1).';
Hfilt_hill = Hfilt_hill / sqrt(sum(abs(Hfilt_hill(:)).^2));

% hill_filt: hill_white after low pass filtering with Hfilt_hill (same size
% as hill_white). Use the filter2 function with the 'same' option.
hill_filt = filter2(Hfilt_hill,hill_white,'same');

% hill: height of the hills (Ny by Nx). Use the colon operator to remove
% Nf_hill_y rows from the top and bottom edges and Nf_hill_x columns from
% the left and right edges of hill_filt.
hill = hill_filt(1+Nf_hill_y:end-Nf_hill_y,1+Nf_hill_x:end-Nf_hill_x);

% Nf_rough_y: size parameter of the low pass filter for the roughness in the
% cross-track dimension. Same as Nf_hill_y but with rough_len.
Nf_rough_y = 2*round(rough_len/dy_map/2);

% Nf_rough_x: size parameter of the low pass filter for the roughness in the
% along-track dimension. Same as Nf_hill_x but with rough_len.
Nf_rough_x = 2*round(rough_len/dx/2);

% rough_white: white Gaussian random matrix of size Ny+2*Nf_rough_y by
% Nx+2*Nf_rough_x with zero mean and a standard deviation of rough_std. Same
% as hill_white (use the randn function). This must be created after
% hill_white.
rough_white = rough_std*randn(Ny+2*Nf_rough_y,Nx+2*Nf_rough_x);

% Hfilt_rough: 2D Hanning low pass filter (Nf_rough_y+1 by Nf_rough_x+1).
% Same as Hfilt_hill (use the hanning function and normalize).
Hfilt_rough = hanning(Nf_rough_y+1) * hanning(Nf_rough_x+1).';
Hfilt_rough = Hfilt_rough / sqrt(sum(abs(Hfilt_rough(:)).^2));

% rough_filt: rough_white after low pass filtering with Hfilt_rough (same
% size as rough_white). Same as hill_filt (use the filter2 function).
rough_filt = filter2(Hfilt_rough,rough_white,'same');

% rough: height of the small scale roughness (Ny by Nx). Same as hill but
% remove Nf_rough_y rows and Nf_rough_x columns from the edges of
% rough_filt.
rough = rough_filt(1+Nf_rough_y:end-Nf_rough_y,1+Nf_rough_x:end-Nf_rough_x);

% z_map: topographic map (Ny by Nx) made up of the addition of hill and
% rough. Height (m) at cross-track position y_map (rows) and along-track
% position x_img (columns). The columns of the map line up with the range
% lines of the SLC images.
z_map = hill + rough;

if exist('z_map','var')
  fprintf('Topographic map height: std %.2f m, min %.2f m, max %.2f m\n', ...
    std(z_map(:)), min(z_map(:)), max(z_map(:)));

  h_fig = figure(1); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(x_img,y_map,z_map);
  hold on;
  % Edges of the radar swath for a flat earth
  h_plot = plot(x_img([1 end]),H*tand(elev0_deg)*[1 1],'k--');
  plot(x_img([1 end]),H*tand(elev1_deg)*[1 1],'k--');
  legend(h_plot,'Swath edges for a flat earth');
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  title('Topographic map')
  xlabel('Along-track, x (m)');
  ylabel('Cross-track, y (m)');
end

%% 5. Baseline error of the secondary pass in figure 2

% aperture_frac: fractional position of each range line along the SAR
% aperture (1 by Nx). It is 0 for the first range line (start of the
% aperture) and 1 for the last range line (end of the aperture).
aperture_frac = (0:Nx-1) / (Nx-1);

% Bx_err: along-track baseline error of the secondary pass for each range
% line (m). 1 by Nx first order polynomial that goes from
% Bx_err_lambda(1) wavelengths at the start of the aperture to
% Bx_err_lambda(2) wavelengths at the end of the aperture.
Bx_err = lambda_fc*(Bx_err_lambda(1) + (Bx_err_lambda(2)-Bx_err_lambda(1))*aperture_frac);

% Bx_true: true along-track baseline for each range line (m). 1 by Nx.
Bx_true = Bx + Bx_err;

% By_err: cross-track baseline error of the secondary pass for each range
% line (m). 1 by Nx first order polynomial that goes from
% By_err_lambda(1) wavelengths at the start of the aperture to
% By_err_lambda(2) wavelengths at the end of the aperture. Use
% aperture_frac and multiply by lambda_fc to convert wavelengths to meters.
By_err = lambda_fc*(By_err_lambda(1) + (By_err_lambda(2)-By_err_lambda(1))*aperture_frac);

% Bz_err: vertical baseline error of the secondary pass for each range line
% (m). Same as By_err but with Bz_err_lambda.
Bz_err = lambda_fc*(Bz_err_lambda(1) + (Bz_err_lambda(2)-Bz_err_lambda(1))*aperture_frac);

% By_true: true cross-track baseline for each range line (m). 1 by Nx. Add
% the nominal baseline and the baseline error.
By_true = By + By_err;

% Bz_true: true vertical baseline for each range line (m). 1 by Nx. Same as
% By_true but with Bz and Bz_err.
Bz_true = Bz + Bz_err;

if exist('Bx_err','var') && exist('By_err','var') && exist('Bz_err','var')
  h_fig = figure(2); set(h_fig,'WindowStyle','docked'); clf;
  plot(x_img,By_err/lambda_fc,'LineWidth',2);
  hold on;
  plot(x_img,Bz_err/lambda_fc,'LineWidth',2);
  plot(x_img,Bx_err/lambda_fc,'LineWidth',2);
  grid on;
  title('Baseline error of the secondary pass')
  xlabel('Along-track, x (m)');
  ylabel('Baseline error (wavelengths)');
  legend('By true','Bz true','Bx true','Location','best');
end

%% 6. Heights at the radar range bins in figure 3

% Nt_pad: number of extra range bins of scatterers that are simulated
% before the first row and after the last row of the SLC images. The
% secondary image is shifted in range relative to the primary image so
% scatterers that are outside of the primary image are in the secondary
% image.
Nt_pad = 16;

% Nt_scat: number of range bins of scatterers
Nt_scat = Nt + 2*Nt_pad;

% r_scat: range from the primary pass to each range bin of scatterers (m).
% Nt_scat by 1 column vector. Same as r_img but with Nt_pad extra range bins
% on each end.
r_scat = r0 + dr*(-Nt_pad:Nt-1+Nt_pad).';

% z_scat: height of the topography at each range bin of scatterers for each
% range line (Nt_scat by Nx). Preallocate with the zeros function.
z_scat = zeros(Nt_scat,Nx);

% Loop through each of the range lines
for x_idx = 1:Nx
  % r_map: range from the primary pass at (y,z) = (0,H) to each position of
  % this range line of the topographic map (Ny by 1). The map positions are
  % (y,z) = (y_map, z_map(:,x_idx)).
  % HERE

  if exist('r_map','var') && any(diff(r_map) <= 0)
    error('Layover in range line %d: the range to the map does not always increase.', x_idx);
  end

  % z_scat(:,x_idx): height where each range circle of radius r_scat
  % intersects this range line of the topographic map. r_map gives range as
  % a function of map position and the map height is known at each map
  % position. Use the interp1 function with the 'spline' method to
  % interpolate the map heights z_map(:,x_idx), which are known at the
  % ranges r_map, to the image heights z_scat(:,x_idx) sampled at the radar
  % range bins given by r_scat. The interpolation allows us to invert the
  % range function and use range as the input. The topography is smooth
  % enough that r_map always increases (no layover) so the inverse exists
  % and interp1 can be used with r_map in the first argument as the "sample
  % points".
  % HERE

  % We could use the interpolation method to find y_scat too, but
  % interpolation is not generally an exact inverse method and we need the
  % geometry to be consistent with the z_scat positions that were chosen.
  % Therefore y_scat is found using geometry.
end

% y_scat: cross-track position of each range bin of scatterers for each
% range line (Nt_scat by Nx). The scatterer is at range r_scat from the
% primary pass at (0,H) and at height z_scat, so solve
% r_scat^2 = y_scat^2 + (H-z_scat)^2 for y_scat.
% HERE

% Bx_slope: change of the true along-track baseline per meter of
% along-track (unitless). The baseline is a first order polynomial so the
% slope is the same for every range line.
Bx_slope = (Bx_true(end) - Bx_true(1)) / (x_img(end) - x_img(1));

% By_slope: change of the true cross-track baseline per meter of
% along-track (unitless)
By_slope = (By_true(end) - By_true(1)) / (x_img(end) - x_img(1));

% Bz_slope: change of the true vertical baseline per meter of along-track
% (unitless)
Bz_slope = (Bz_true(end) - Bz_true(1)) / (x_img(end) - x_img(1));

% track1_dir: direction vector of the primary pass (1 by 3, [x y z]). Units
% of meters of movement per meter of along-track change in the primary
% pass.
track1_dir = [1 0 0];

% track2_dir: direction vector of the secondary pass (1 by 3, [x y z]).
% In addition to the primary track1_dir, this should also include the
% baseline slope components. All are in meters of movement per meter of
% along-track change in the primary pass.
track2_dir = track1_dir + [Bx_slope, By_slope, Bz_slope];

% track2_dir_length: scalar equal to the length of track2_dir
track2_dir_length = vecnorm(track2_dir);

% x_shift_scat: along-track shift of each scatterer in the secondary image
% (Nt_scat by Nx, m). A SAR image is focused to zero Doppler, so a
% scatterer is imaged in the range line where the pass is closest to it:
% the scatterer is in the plane that is perpendicular to the pass at that
% range line. For the primary pass this is the scatterer's own range line,
% x_img. The secondary pass is tilted and shifted along-track so the
% closest approach is at a different range line.
%
% Let d be the vector from the scatterer to the secondary pass position for
% this same pixel so it is offset by the true baseline:
%   d = (Bx_true, By_true-y_scat, H+Bz_true-z_scat)
%
% The x-offset along the secondary along-track is then the projection of d
% onto along-track (the negative sign occurs because of the direction d
% points in):
%   x_shift_scat_prime = -dot(d, track2_dir/track2_dir_length )
%
% To then convert this to the secondary baseline's nominal along-track
% offset we need to account for the slight expansion/contraction of the
% along-track due to the baseline errors (which include a varying
% along-track position error or error in dx that is captured by the length
% of track2_dir).
%   x_shift_scat = x_shift_scat_prime ./ track2_dir_length
%
% This can all be done in one line for the whole image, but you have to do
% the dot product since the image variables use dimensions 1 and 2 and it
% is inconvenient to use the third dimension to have the dot product to
% operate on. You can also write this as a loop for each pixel in the image
% and use the dot function which is easier to code and still plenty fast.
% HERE

if exist('y_scat','var') && exist('x_shift_scat','var')
  % x2_scat: along-track position of each scatterer in the secondary image
  % (Nt_scat by Nx, m)
  x2_scat = x_img + x_shift_scat;

  % r2_scat: range from the secondary pass to each scatterer at the closest
  % approach (Nt_scat by Nx). We find this by forming the triangle of "d",
  % "x_shift_scat_prime", and our desired "r2_scat" and using the
  % Pythagorean theorem:
  %   r2_scat^2 = dot(d,d) - x_shift_scat^2 * dot(track2_dir,track2_dir)
  % Bx_true, By_true, and Bz_true are 1 by Nx row vectors so they expand
  % automatically to every row.
  %
  % This calculation can be done as a single vector operation as long as
  % the dot products are done yourself (you square and add the components)
  % since the image variables use dimensions 1 and 2. You can also write
  % this as a loop for each pixel in the image and use the dot function
  % which is easier to code and still plenty fast.
  % HERE
end

if exist('z_scat','var')
  h_fig = figure(3); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(x_img,r_scat,z_scat);
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  title('True height at the radar range bins')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');
end

%% 7. Simulate the primary and secondary SLC images in figure 4, 5

% scat: complex scattering coefficient of every scatterer (Nt_scat by Nx).
% Independent complex Gaussian with zero mean and a variance of 1. Use the
% randn function twice (real part first, then imaginary part) and divide by
% sqrt(2):
%   (randn(Nt_scat,Nx) + 1i*randn(Nt_scat,Nx)) / sqrt(2)
% The two way propagation phase to the primary pass is included in scat.
scat = (randn(Nt_scat,Nx) + 1i*randn(Nt_scat,Nx)) / sqrt(2);

% noise_std: standard deviation of the additive noise that gives a signal to
% noise ratio of SNR_dB when the signal variance is 1
noise_std = 10^(-SNR_dB/20);

% primary_noise: additive noise of the primary image (Nt by Nx). Independent
% complex Gaussian with zero mean and a standard deviation of noise_std.
% Same as scat (use the randn function twice and divide by sqrt(2)) but Nt
% by Nx and multiplied by noise_std. This must be created after scat.
primary_noise = noise_std*(randn(Nt,Nx) + 1i*randn(Nt,Nx)) / sqrt(2);

% secondary_noise: additive noise of the secondary image (Nt by Nx). Same
% as primary_noise. This must be created after primary_noise.
secondary_noise = noise_std*(randn(Nt,Nx) + 1i*randn(Nt,Nx)) / sqrt(2);

% primary_signal: signal component of the primary image (Nt by Nx). Each
% pixel of the primary image is one scatterer. Use the colon operator to
% remove the Nt_pad extra range bins from the top and bottom of scat.
primary_signal = scat(1+Nt_pad:end-Nt_pad,:);

% secondary_signal: signal component of the secondary image (Nt by Nx).
% Preallocate with the zeros function.
secondary_signal = zeros(Nt,Nx);

if exist('r2_scat','var') && exist('x2_scat','var')
  % Loop through each of the range lines of scatterers

  for x_idx = 1:Nx
    % secondary_signal: the secondary image has the same scatterers as the
    % primary image with three differences caused by the baseline:
    % 1. Phase: the two way range to each scatterer is r2_scat instead of
    %    r_scat so each scatterer is multiplied by
    %    exp(-1i*4*pi/lambda_fc*(r2_scat(:,x_idx) - r_scat))
    % 2. Range position: each scatterer is at range r2_scat instead of r_scat
    %    so its impulse response in range, sinc((r - r2_scat)/dr), is centered
    %    on a different (non-integer) range bin.
    % 3. Along-track position: each scatterer is at along-track position
    %    x2_scat instead of x_img(x_idx) so its impulse response along-track,
    %    sinc((x - x2_scat)/dx), is centered on a different (non-integer)
    %    range line.
    % The image is the sum of the two dimensional impulse responses of all
    % the scatterers. The scatterers of range line x_idx are added to every
    % column of the image in three steps:
    % 1. Make the Nt by Nt_scat matrix of range impulse responses with the
    %    sinc function: element (m,k) is the response of scatterer k in row m
    %    of the image which is the sinc of (r_img(m) - r2_scat(k,x_idx))/dr.
    %    Use the transpose of the r2_scat column so that the column vector
    %    r_img and the row vector expand automatically to the matrix.
    % 2. Make the Nt_scat by Nx matrix of along-track impulse responses with
    %    the sinc function: element (k,n) is the response of scatterer k in
    %    column n of the image which is the sinc of (x_img(n) -
    %    x2_scat(k,x_idx))/dx. Multiply each row by its scattering "scat"
    %    with the phase difference from r2_scat-r_scat applied (the Nt_scat
    %    by 1 column vector expands automatically to every column).
    % 3. Use the matrix multiply operator * to multiply the (Nt x Nt_scat)
    %    matrix from step 1 by the (Nt_scat x Nx) matrix from step 2 and
    %    add the Nt by Nx result to secondary_signal.
    % Note: each loop calculates the 2D response across the entire SAR
    % image for all targets in range line x_idx. So the form of the
    % equation should be: "secondary_signal = secondary_signal + RLINE;"
    % HERE
  end
end

% raw: structure with the simulated SLC images in the same format as the
% data file that is loaded in hw7_problem2
%  .primary_img: primary SLC image (Nt by Nx), signal plus noise
%  .secondary_img: secondary SLC image (Nt by Nx), signal plus noise
raw = [];
raw.primary_img = primary_signal + primary_noise;
raw.secondary_img = secondary_signal + secondary_noise;

% img: structure with the image size in the same format as hw7_problem2
%  .Nr: number of rows in the SLC images
%  .Nc: number of columns in the SLC images
img = [];
img.Nr = Nt;
img.Nc = Nx;

if exist('primary_signal','var') && exist('primary_noise','var') && exist('secondary_noise','var')
  fprintf('Verify primary SNR %.2f dB and secondary SNR %.2f dB are close to %g dB\n', ...
    10*log10(var(primary_signal(:))/var(primary_noise(:))), ...
    10*log10(var(secondary_signal(:))/var(secondary_noise(:))), SNR_dB);
end

if isfield(raw,'primary_img') && isfield(raw,'secondary_img')
  % The primary and secondary images are plotted in consecutive figures so
  % that the shift between them is easy to see by switching back and forth
  % between the two figures. The axes are linked so that zooming in one
  % figure zooms the other figure.
  h_fig = figure(4); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(db(raw.primary_img));
  h_axes = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Relative power (dB)');
  title('Primary image')
  xlabel('Column');
  ylabel('Row');

  h_fig = figure(5); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(db(raw.secondary_img));
  h_axes(2) = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Relative power (dB)');
  title('Secondary image')
  xlabel('Column');
  ylabel('Row');

  linkaxes(h_axes);
end

%% 8. Ground control points and ground truth in figure 6

% hw9_problem2 needs ground control points, which are pixels of the primary
% image with a known height. It does not use anything else from the
% simulation: the ground truth is only used to plot the errors of its
% results.

% gcp_rows: row of each of the four ground control points in the primary
% image. The points are at 20% and 80% of the image size in each dimension
% in this order: (20%,20%), (80%,20%), (20%,80%), (80%,80%) where the first
% number is the row and the second number is the column. Use the round
% function on [0.2 0.8 0.2 0.8]*Nt.
% HERE

% gcp_cols: column of each of the four ground control points in the primary
% image. Use the round function on [0.2 0.2 0.8 0.8]*Nx.
% HERE

% gcp_idx: linear index of each of the four ground control points in the
% primary image (1 by 4). Use the sub2ind function with the image size
% [Nt Nx], gcp_rows, and gcp_cols.
% HERE

% z_true: true height of every pixel in the primary image (Nt by Nx). The
% rows are offset by the Nt_pad extra range bins of z_scat.
z_true = z_scat(Nt_pad+(1:Nt),:);

if exist('r2_scat','var')
  % r2_true: true range from the secondary pass to every pixel in the primary
  % image (Nt by Nx)
  r2_true = r2_scat(Nt_pad+(1:Nt),:);

  % phase_true: true absolute phase of every pixel in the primary image (Nt
  % by Nx, radians). This is the absolute phase equation with r2_true and
  % r_img. It uses perfect knowledge of the topography and of the baseline.
  phase_true = -4*pi/lambda_fc*(r2_true - r_img);
end

if exist('gcp_idx','var')
  % gcp_z: known height of each of the four ground control points (1 by 4,
  % m)
  % HERE
end

if exist('gcp_rows','var') && exist('gcp_cols','var')
  h_fig = figure(6); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(z_true);
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  hold on;
  h_plot = plot(gcp_cols,gcp_rows,'rx','MarkerSize',12,'LineWidth',2);
  legend(h_plot,'Ground control points');
  title('True height of the primary image pixels')
  xlabel('Column');
  ylabel('Row');
end

%% 9. Processing parameters of this data set

% hw9_problem2 reads these parameters from the file so that the same script
% processes any data set. They depend on the geometry and on the quality of
% the data, so each data set has its own values. All of them are in pixels
% of the SLC images.

% Nr_guard: number of rows on the top and bottom borders of the image that
% are excluded from the coregistered output image so that the search tiles
% and the misregistration search offsets stay inside the image
Nr_guard = 50;

% Nc_guard: number of columns on the left and right borders of the image
% that are excluded from the coregistered output image
Nc_guard = 50;

% Nr_offsets: [min max] row misregistration search range of the secondary
% image relative to the primary image. The cross-track baseline moves each
% scatterer by about By*sin(theta)/dr range bins (5 to 7 rows) to an
% earlier row of the secondary image, so the search range is negative.
Nr_offsets = [-10 -1];

% Nc_offsets: [min max] column misregistration search range of the
% secondary image relative to the primary image
Nc_offsets = [-7 6];

% tile_size_coherent: tile size in rows and in columns for the coherent
% coregistration method (odd). The phase difference between the two images
% must change by much less than one cycle across a tile.
tile_size_coherent = 15;

% tile_size_incoherent: tile size in rows and in columns for the incoherent
% coregistration method (odd). A power detected pixel is a noisier
% measurement than a complex pixel so a larger tile is used.
tile_size_incoherent = 31;

% Nr_tile_step: spacing between the centers of neighboring tiles in rows
Nr_tile_step = 7;

% Nc_tile_step: spacing between the centers of neighboring tiles in columns
Nc_tile_step = 7;

% offset_tol: largest difference between the offset of a tile and a smooth
% surface fitted to the offsets of all the tiles (pixels). A tile with a
% larger difference has a bad cross correlation peak and its offset is
% replaced by the surface.
offset_tol = 1;

% Nlooks_r: number of rows that are averaged for each pixel of the
% multilooked interferogram (looks in range, odd)
Nlooks_r = 3;

% Nlooks_c: number of columns that are averaged for each pixel of the
% multilooked interferogram (looks along-track, odd)
Nlooks_c = 3;

% Nr_ml_step: spacing in rows between neighboring pixels of the multilooked
% interferogram. The simulated images are small, so every pixel is kept
% (the look windows overlap).
Nr_ml_step = 1;

% Nc_ml_step: spacing in columns between neighboring pixels of the
% multilooked interferogram
Nc_ml_step = 1;

% cor_min: correlation below which a pixel of the multilooked interferogram
% is masked out. The simulated images are correlated everywhere so no pixel
% is masked out.
cor_min = 0;

%% 10. Save SLC file

% The SLC file has everything that hw9_problem2 needs. hw9_problem2 only
% uses this file, so it processes any data set that is stored in this
% format.

if exist('gcp_rows','var') && exist('gcp_cols','var') && exist('gcp_z','var') ...
    && exist('phase_true','var') && exist('x2_scat','var')
  % sys: structure with the radar parameters, the baseline, and the
  % processing parameters
  %  .name: name of the data set
  %  .lambda_fc: wavelength at the center frequency (m)
  %  .H: height of the primary pass above the reference surface of the
  %    earth (m)
  %  .Re: radius of the earth (m). Inf is a flat earth.
  %  .By: nominal cross-track (y) baseline (m)
  %  .Bz: nominal vertical (z) baseline (m)
  %  .B_err_max_lambda: largest baseline error that the baseline estimation
  %    searches for in each of its unknowns (wavelengths)
  %  .Nr_guard, .Nc_guard, .Nr_offsets, .Nc_offsets, .tile_size_coherent,
  %    .tile_size_incoherent, .Nr_tile_step, .Nc_tile_step, .offset_tol,
  %    .Nlooks_r, .Nlooks_c, .Nr_ml_step, .Nc_ml_step, .cor_min: processing
  %    parameters, see section 9
  sys = [];
  sys.name = 'sim';
  sys.lambda_fc = lambda_fc;
  sys.H = H;
  sys.Re = Re;
  sys.By = By;
  sys.Bz = Bz;
  sys.B_err_max_lambda = B_err_max_lambda;
  sys.Nr_guard = Nr_guard;
  sys.Nc_guard = Nc_guard;
  sys.Nr_offsets = Nr_offsets;
  sys.Nc_offsets = Nc_offsets;
  sys.tile_size_coherent = tile_size_coherent;
  sys.tile_size_incoherent = tile_size_incoherent;
  sys.Nr_tile_step = Nr_tile_step;
  sys.Nc_tile_step = Nc_tile_step;
  sys.offset_tol = offset_tol;
  sys.Nlooks_r = Nlooks_r;
  sys.Nlooks_c = Nlooks_c;
  sys.Nr_ml_step = Nr_ml_step;
  sys.Nc_ml_step = Nc_ml_step;
  sys.cor_min = cor_min;

  % img: the image size (set in section 7) and the axes of the SLC images
  %  .Nr: number of rows in the SLC images
  %  .Nc: number of columns in the SLC images
  %  .r: range from the primary pass to each row of the primary image (Nr
  %    by 1, m)
  %  .x: along-track position of each column of the primary image (1 by Nc,
  %    m)
  %  .aperture_frac: fractional position along the SAR aperture of each
  %    column of the primary image (1 by Nc)
  img.r = r_img;
  img.x = x_img;
  img.aperture_frac = aperture_frac;

  % gcp: structure with the table of ground control points. Each field is a
  % row vector with one element per ground control point.
  %  .rows: row of each ground control point in the primary image
  %  .cols: column of each ground control point in the primary image
  %  .z: known height of each ground control point above the reference
  %    surface of the earth (m)
  gcp = [];
  gcp.rows = gcp_rows;
  gcp.cols = gcp_cols;
  gcp.z = gcp_z;

  % truth: structure with the ground truth. Only truth.z is in every SLC
  % file. The other fields are only known for simulated data.
  %  .z: true height of every pixel in the primary image (Nr by Nc, m)
  %  .phase: true absolute phase of every pixel in the primary image (Nr by
  %    Nc, radians)
  %  .By_err: true cross-track baseline error for each column of the
  %    primary image (1 by Nc, m)
  %  .Bz_err: true vertical baseline error for each column of the primary
  %    image (1 by Nc, m)
  %  .Bx_err_lambda: true along-track baseline error at the [start end] of
  %    the SAR aperture (wavelengths)
  %  .By_err_lambda: true cross-track baseline error at the [start end] of
  %    the SAR aperture (wavelengths)
  %  .Bz_err_lambda: true vertical baseline error at the [start end] of the
  %    SAR aperture (wavelengths)
  %  .row_offset: true row offset of the secondary image for every pixel in
  %    the primary image (Nr by Nc, pixels)
  %  .col_offset: true column offset of the secondary image for every pixel
  %    in the primary image (Nr by Nc, pixels)
  truth = [];
  truth.z = z_true;
  truth.phase = phase_true;
  truth.By_err = By_err;
  truth.Bz_err = Bz_err;
  truth.Bx_err_lambda = Bx_err_lambda;
  truth.By_err_lambda = By_err_lambda;
  truth.Bz_err_lambda = Bz_err_lambda;
  truth.row_offset = (r_img - r2_true) / dr;
  truth.col_offset = (x_img - x2_scat(Nt_pad+(1:Nt),:)) / dx;

  % fn_slc: SLC file name
  fn_slc = fullfile(my_temp_dir,'slc_sim_hw9.mat');
  save(fn_slc,'sys','raw','img','gcp','truth','-v7.3','-nocompression');
  fprintf('Saved SLC file %s\n', fn_slc);
else
  fprintf('The SLC file was not saved: a variable that it needs does not exist yet\n');
end

hw9_problem1_check;
