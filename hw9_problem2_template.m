% 2026 EECS 800 hw9 problem 2 InSAR processing: coregistration,
% interferogram, topography, and baseline estimation
%
% End to end InSAR processing of two single look complex (SLC) images into
% a digital elevation model (DEM). The SLC file is created by hw9_problem1
% from simulated data. The flat earth phase is removed from the primary
% image, the secondary image is coregistered to the primary image, and the
% flattened interferogram is formed, multilooked, and unwrapped with
% snaphu. The flat earth phase is added back in and the absolute phase is
% converted to height. The baseline that the processing is given (the
% nominal baseline) has an unknown error. The error is estimated from
% ground control points with a global optimization and the DEM is then made
% again with the estimated baseline. At the end the DEM is compared with
% the true height.
%
% Nothing in this script depends on how the SLC images were made. Every
% parameter comes from the SLC file, so another data set is processed by
% changing the file name in section 2 (hw9_problem3 does this for satellite
% SAR images). The true height is only used to plot the errors of the
% results.
%
% Portions of hw7_problem2 (coregistration) and of hw8_problem2 (snaphu)
% are reused. Paste the code from your own solutions to those homeworks
% where noted and make the changes that are listed there (some figure
% numbers must be changed). The functions hw9_look_angle.m and
% hw9_phase2dem.m must also be completed (start from
% hw9_look_angle_template.m and hw9_phase2dem_template.m in the
% eecs800helper directory). Each function has a check function,
% hw9_look_angle_check and hw9_phase2dem_check, that calls it with test
% inputs. Run the two check functions before you run this script. They also
% run at the end of this script.
%
% Geometry
% * x is along-track and points in the direction that the radar flies, y is
% cross-track (ground range) and always points toward the swath (is always
% positive) and can be interpreted as left or right looking, and z is up.
% The look angle theta, measured from nadir, is positive toward the swath.
% The reference surface of the earth is height 0: the plane z = 0 for a
% flat earth (Re = Inf) and a sphere of radius Re for a spherical earth.
% The primary pass is at y = 0. The start of the trajectory is at x = 0.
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
% * The secondary pass is at (y,z) = (By,Bz) relative to the primary pass
% plus a baseline error that changes linearly along the SAR aperture (x).
% The processing only knows the nominal baseline (0,By,Bz).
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
% * rows are the first dimension of the image matrix (range)
% * columns are the second dimension of the image matrix (along-track, one
% column per range line)
% * The SLC images are img.Nr by img.Nc.
% * The coregistered images and the single look interferogram are Nr by Nc
% (the guard rows and columns on each edge of the SLC images are removed).
% The comments call this the output image.
% * The multilooked interferogram and every image that is made from it are
% Nr_ml by Nc_ml. The comments call this the multilooked image.
% * The coregistration sign convention is the same as hw7_problem2:
%   secondary_img(r,c) = primary_img(r + shift_row, c + shift_col)
%   secondary_img_resampled(r,c) = secondary_img(r - lag_row, c - lag_col)
%
% Phase
% * The interferogram is conj(primary) .* secondary so the absolute phase is
% -4*pi/lambda_fc*(r2 - r).
% * The flat earth phase is the absolute phase of a pixel that is on the
% reference surface (height 0), calculated with the nominal baseline. The
% flattened interferogram is the interferogram with the flat earth phase
% removed.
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
% time the script is run. The particle swarm optimization in the baseline
% estimation uses random numbers.
rng(0);

% snaphu_path: path to the snaphu executable. On Windows, build.sh from
% snaphu-win prints this path when it finishes (the "For Windows programs"
% line). On Linux this is the snaphu file in the bin directory that snaphu
% was installed to. See hw8_problem2.
snaphu_path = 'C:\git\snaphu-win\build\windows\snaphu.exe'; % Update this if needed

%% 2. Load SLC file

% fn_slc: SLC file name. Change this file name to process another data
% set.
fn_slc = fullfile(my_temp_dir,'slc_sim_hw9.mat');
load(fn_slc); % Loads sys, raw, img, gcp, and truth

% lambda_fc: wavelength at the center frequency (m)
lambda_fc = sys.lambda_fc;

% H: height of the primary pass above the reference surface of the earth
% (m)
H = sys.H;

% Re: radius of the earth (m). Inf is a flat earth.
Re = sys.Re;

% By: nominal cross-track (y) baseline (m). Position of the secondary pass
% relative to the primary pass.
By = sys.By;

% Bz: nominal vertical (z) baseline (m)
Bz = sys.Bz;

% B_err_max_lambda: largest baseline error that the baseline estimation
% searches for in each of its unknowns (wavelengths)
B_err_max_lambda = sys.B_err_max_lambda;

% r_img: range from the primary pass to each row of the primary image (m).
% img.Nr by 1 column vector.
r_img = img.r;

% x_img: along-track position of each column of the primary image (m). 1 by
% img.Nc row vector.
x_img = img.x;

% aperture_frac: fractional position along the SAR aperture of each column
% of the primary image (1 by img.Nc). It is 0 at the start of the aperture
% and 1 at the end of the aperture.
aperture_frac = img.aperture_frac;

% gcp_rows_img: row of each ground control point in the primary image (row
% vector)
gcp_rows_img = gcp.rows;

% gcp_cols_img: column of each ground control point in the primary image
% (row vector)
gcp_cols_img = gcp.cols;

% gcp_z: known height of each ground control point above the reference
% surface (row vector, m)
gcp_z = gcp.z;

% z_true_img: true height of every pixel in the primary image (img.Nr by
% img.Nc, m). It is NaN where the true height is not known. It is only
% used to plot the errors of the results.
z_true_img = truth.z;

if isfield(truth,'phase')
  % These fields of the ground truth are only in the file for simulated
  % data. They are only used to plot the errors of the results.

  % phase_true_img: true absolute phase of every pixel in the primary image
  % (img.Nr by img.Nc, radians)
  phase_true_img = truth.phase;

  % By_err: true cross-track baseline error for each column of the primary
  % image (m). Same size as x_img.
  By_err = truth.By_err;

  % Bz_err: true vertical baseline error for each column of the primary
  % image (m). Same size as x_img.
  Bz_err = truth.Bz_err;

  % By_err_lambda: true cross-track baseline error at the [start end] of
  % the SAR aperture (wavelengths)
  By_err_lambda = truth.By_err_lambda;

  % Bz_err_lambda: true vertical baseline error at the [start end] of the
  % SAR aperture (wavelengths)
  Bz_err_lambda = truth.Bz_err_lambda;
end

fprintf('Loaded %s: data set "%s", %d by %d SLC images, %d ground control points\n', ...
  fn_slc, sys.name, img.Nr, img.Nc, length(gcp_z));
if isfield(sys,'credit')
  fprintf('%s\n', sys.credit);
end
if isfield(sys,'credit_dem')
  fprintf('%s\n', sys.credit_dem);
end

%% 3. Flat earth phase

% The flat earth phase is the phase of the interferogram for a pixel that
% is on the reference surface of the earth (height 0). The reference
% surface is a plane when Re is Inf. For a satellite SAR it is a sphere of
% radius Re and this phase is also called the curved earth phase. It only
% depends on the nominal baseline, and it is most of the phase of the
% interferogram: it changes by many cycles across the swath. It is removed
% here, before the coregistration, by adding it to the phase of the primary
% image. The primary and secondary images then have nearly the same phase
% for the same scatterer, so that:
% * The complex images can be cross correlated to estimate the
% coregistration offsets (flattening necessary for COHERENT
% coregistration).
% * The interferogram that is formed after the coregistration is already
% flattened which is necessary for phase unwrapping: conj(primary .*
% exp(1i*phase_flat)) .* secondary is the interferogram multiplied by
% exp(-1i*phase_flat).
%
% The baseline error and the topography are unknown at this stage so they
% are not used. The phase that they cause is the phase that is left in the
% flattened interferogram.

% theta_flat: look angle from nadir to each row of the primary image for a
% pixel on the reference surface (radians). img.Nr by 1. Use your
% hw9_look_angle function with r_img, a height of 0, H, and Re.
% HERE

% y_flat: cross-track position of each row of the primary image for a pixel
% on the reference surface (m). img.Nr by 1. The pixel is at range r_img
% and look angle theta_flat from the primary pass. It is important to
% calculate y_flat using the range and the look angle because the reference
% surface can be flat (Re=inf) or a spherical Earth (Re<inf).
% HERE

% r2_flat: range from the nominal position of the secondary pass to each
% row of the primary image for a pixel on the reference surface (m). img.Nr
% by 1. Relative to the primary pass, the pixel is at
%  * (y,z) = (y_flat, -r_img*cos(theta_flat))
% For a flat earth r_img*cos(theta_flat) is always H, but for a spherical
% earth it is not constant. The secondary pass relative to the primary pass
% is:
%  * (y,z) = (By,Bz)
% HERE

% phase_flat: flat earth phase of each row of the primary image (radians).
% img.Nr by 1. This is the absolute interferometric phase of a pixel on the
% reference surface when the interferogram is formed as
% secondary.*conj(primary). r2_flat is the expected secondary pass range to
% each coregistered pixel and r_img is the primary pass range to each
% pixel.
% HERE

% primary_img_flat: flattened primary image (img.Nr by img.Nc). Multiply
% raw.primary_img by exp(1i*phase_flat), which gives the primary image the
% phase of the secondary image wherever the ground is on the reference
% surface. The column vector expands automatically to every column. The
% sign is positive because the primary image is conjugated in the
% interferogram.
% HERE

%% 4. Coregistration setup

% Same as hw7_problem2 section 3 "Coregistration setup" except:
% * The method that estimates the offsets is chosen with coreg_method.
% * The primary image is the flattened primary image.
% * The number of guard rows and columns comes from the SLC file.

% coreg_method: method that is used to estimate the coregistration offsets
%  'coherent': cross correlation of the complex images, the same as
%    hw7_problem2. The flattened primary image must be used: without
%    flattening, the phase difference between the two images changes by
%    more than one cycle across a tile and the cross correlation has no
%    peak. The baseline error and the topography still leave a phase
%    difference that changes across a tile, so the tiles must be small (see
%    tile_size in the next section).
%  'incoherent': cross correlation of the power detected images. The phase
%    is not used, so the tiles can be large. Power detection doubles the
%    bandwidth of the image, so the complex images are oversampled by 2
%    before power detection to avoid aliasing, and the offsets are
%    estimated on the oversampled images.
% Run the script with each method and compare the offset errors that are
% printed after the offsets are interpolated to every pixel.
coreg_method = 'incoherent';

% Nr_guard: number of rows on the top and bottom borders of the image that
% are excluded from the coregistered output image so that the search tiles
% and the misregistration search offsets stay inside the image
Nr_guard = sys.Nr_guard;

% Nc_guard: number of columns on the left and right borders of the image
% that are excluded from the coregistered output image
Nc_guard = sys.Nc_guard;

% rows_out: rows of raw.primary_img that are in the coregistered output
% image
rows_out = 1+Nr_guard : img.Nr-Nr_guard;

% cols_out: columns of raw.primary_img that are in the coregistered output
% image
cols_out = 1+Nc_guard : img.Nc-Nc_guard;

% Nr: number of rows in the coregistered output image
Nr = length(rows_out);

% Nc: number of columns in the coregistered output image
Nc = length(cols_out);

% r_out: range from the primary pass to each row of the coregistered output
% image (m). Nr by 1 column vector. Use rows_out to index r_img.
r_out = r_img(rows_out);

% x_out: along-track position of each column of the coregistered output
% image (m). 1 by Nc row vector. Use cols_out to index x_img.
x_out = x_img(cols_out);

% aperture_frac_out: fractional position along the SAR aperture of each
% column of the coregistered output image (1 by Nc). Use cols_out to index
% aperture_frac.
aperture_frac_out = aperture_frac(cols_out);

if strcmpi(coreg_method,'coherent')
  % coreg_os: oversampling factor of the images that are used for
  % estimating the offsets (primary_img_all and secondary_img_all) relative
  % to the SLC images. Pixel m of the SLC images is pixel
  % coreg_os*(m-1)+1 of these images.
  coreg_os = 1;

  if exist('primary_img_flat','var')
    % primary_img_all: full primary image used for estimating the offsets.
    % For the coherent method this is the flattened primary image.
    primary_img_all = primary_img_flat;
  end

  % secondary_img_all: full secondary image used for estimating the
  % offsets. For the coherent method this is raw.secondary_img.
  secondary_img_all = raw.secondary_img;
else
  % coreg_os: the images are oversampled by 2 for the incoherent method
  coreg_os = 2;

  % primary_img_all: for the incoherent method raw.primary_img is
  % oversampled by coreg_os in each dimension with the interpft function,
  % power detected, and the mean of all the pixels is subtracted. The mean
  % is subtracted so that the cross correlation is of the changes in power
  % from pixel to pixel (the speckle pattern) and not of the mean power.
  primary_img_all = interpft(interpft(raw.primary_img,coreg_os*img.Nr,1),coreg_os*img.Nc,2);
  primary_img_all = abs(primary_img_all).^2;
  primary_img_all = primary_img_all - mean(primary_img_all(:));

  % secondary_img_all: same as primary_img_all but with raw.secondary_img
  secondary_img_all = interpft(interpft(raw.secondary_img,coreg_os*img.Nr,1),coreg_os*img.Nc,2);
  secondary_img_all = abs(secondary_img_all).^2;
  secondary_img_all = secondary_img_all - mean(secondary_img_all(:));
end

if exist('primary_img_flat','var')
  % primary_img: output region of the flattened primary image (Nr by Nc).
  % Use rows_out and cols_out to index primary_img_flat.
  primary_img = primary_img_flat(rows_out,cols_out);
end

%% 5. Tile-based cross correlation

% Same as hw7_problem2 section 7 "Tile-based cross correlation" except:
% * The tile size depends on coreg_method. The tile size, the spacing of the
% tiles, and the search range come from the SLC file because they depend on
% the data set.
% * The tiles are cut from primary_img_all and secondary_img_all, which are
% oversampled by coreg_os relative to the SLC images. The tile size, the
% search range, and the tile positions are converted to pixels of these
% images here. The offsets are converted back to pixels of the SLC images
% after the loop through the tiles.
% * Only the interior of the valid lags is searched for the peak of the
% cross correlation, so that the polynomial peak fit never uses a lag that
% is outside of the valid lags.
% The max function compares the magnitudes of complex numbers and the db
% function takes the magnitude, so the code from hw7_problem2 works on the
% complex images and on the power detected images.

% Mr: oversampling factor of the cross correlation in the row dimension
Mr = 4;

% Mc: oversampling factor of the cross correlation in the column dimension
Mc = 4;

% rel_rows: rows relative to the peak used in the polynomial peak fit
rel_rows = -2:2;

% rel_cols: columns relative to the peak used in the polynomial peak fit
rel_cols = -2:2;

% tile_size: tile size in rows and in columns in pixels of the SLC images
% (should be odd so the tile center is a pixel)
% * Coherent: the cross correlation adds up the product of the two tiles
% coherently, so the phase difference between the two images must change by
% much less than one cycle across a tile. With the baseline error and the
% topography of the simulated data it changes by up to 0.5 cycles across 15
% pixels and by up to 1 cycle across 31 pixels. A 31 by 31 tile gives the
% wrong peak in about 6% of the tiles and a 15 by 15 tile in none.
% * Incoherent: the phase is not used. A power detected pixel is a noisier
% measurement than a complex pixel so a larger tile is used.
if strcmpi(coreg_method,'coherent')
  tile_size = sys.tile_size_coherent;
else
  tile_size = sys.tile_size_incoherent;
end

% Nr_tile: tile size in rows in pixels of primary_img_all (odd)
Nr_tile = coreg_os*(tile_size-1) + 1;

% Nc_tile: tile size in columns in pixels of primary_img_all (odd)
Nc_tile = coreg_os*(tile_size-1) + 1;

% Nr_tile_step: spacing between the centers of neighboring tiles in rows of
% the SLC images
Nr_tile_step = sys.Nr_tile_step;

% Nc_tile_step: spacing between the centers of neighboring tiles in columns
% of the SLC images
Nc_tile_step = sys.Nc_tile_step;

% Nr_offsets: [min max] row misregistration search range of the secondary
% image relative to the primary image in pixels of primary_img_all. The
% search range in pixels of the SLC images is sys.Nr_offsets: the baseline
% moves each scatterer to a different row of the secondary image and the
% search range must include that row offset everywhere in the image.
Nr_offsets = coreg_os*sys.Nr_offsets;

% Nc_offsets: [min max] column misregistration search range of the
% secondary image relative to the primary image in pixels of
% primary_img_all. The search range in pixels of the SLC images is
% sys.Nc_offsets.
Nc_offsets = coreg_os*sys.Nc_offsets;

% Nr_zero: number of rows in the zero padded tiles. Zero padding prevents
% circular convolution problems. (This is more than necessary, but
% efficiency was not the main priority here.)
Nr_zero = 2*(Nr_tile + diff(Nr_offsets));

% Nc_zero: number of columns in the zero padded tiles
Nc_zero = 2*(Nc_tile + diff(Nc_offsets));

% rows_tile: row of the center of each tile in the SLC images. The tile
% centers span rows_out. Column vector. The offset estimated for each tile
% is assigned to the tile center.
rows_tile = ( rows_out(1) : Nr_tile_step : rows_out(end) ).';

% cols_tile: column of the center of each tile in the SLC images. The tile
% centers span cols_out. Row vector.
cols_tile = ( cols_out(1) : Nc_tile_step : cols_out(end) );

% Nr_0_list: start row of each tile in primary_img_all. Column vector. The
% tile center is converted to pixels of primary_img_all and half of the
% tile size is subtracted.
Nr_0_list = coreg_os*(rows_tile-1) + 1 - (Nr_tile-1)/2;

% Nc_0_list: start column of each tile in primary_img_all. Row vector.
Nc_0_list = coreg_os*(cols_tile-1) + 1 - (Nc_tile-1)/2;

% Nr_search: number of row lags to search through in the cross
% correlation (only the valid offsets)
Nr_search = diff(Nr_offsets);

% Nc_search: number of column lags to search through in the cross
% correlation (only the valid offsets)
Nc_search = diff(Nc_offsets);

% search_rows: rows of the oversampled tile cross correlation that are
% searched for the peak. The valid lags are the first Nr_search*Mr rows.
% The polynomial peak fit uses the rows rel_rows around the peak, so the
% first -rel_rows(1) rows and the last rel_rows(end) rows of the valid lags
% are not searched. Without this a peak on the edge of the valid lags
% stops the script with an index error.
search_rows = 1-rel_rows(1) : Nr_search*Mr-rel_rows(end);

% search_cols: columns of the oversampled tile cross correlation that are
% searched for the peak. Same as search_rows but with Nc_search, Mc, and
% rel_cols.
search_cols = 1-rel_cols(1) : Nc_search*Mc-rel_cols(end);

% PASTE from your hw7_problem2.m here, in this order:
%
% 1. From section 6 "Full-image polynomial peak fit": the line "% A: least
% squares model matrix, one row per fit pixel:"
% 2. Up to, but not including, the line "% x: Use the pinv function on A
% to calculate the least squares solution of"
%
% Then change the pasted code:
% a. Remove the two assignments to "b"
%
% 3. From section 7 "Tile-based cross correlation": the line "% Nr_zero_M:
% number of rows in the oversampled tile cross correlation"
% 4. To the end of the for loops through each of the tiles.
%
% Then change the pasted code:
% b. Delete the four blocks inside the loop through the tiles that start
%    with "if Nr_0_idx == 1 && Nc_0_idx == 1". They print the lags and plot
%    figures 8, 9, and 10 for the first tile. They are not needed here and
%    figure 10 is used for another figure in this script.
% c. Search only the interior of the valid lags for the peak of
%    xcorr_tile_M. (Skip this change if your hw7_problem2 already uses
%    search_rows and search_cols: the HW7 template was fixed this way after
%    HW7 was due.) In the call to the max function replace
%      xcorr_tile_M(1:Nr_search*Mr,1:Nc_search*Mc)
%    with
%      xcorr_tile_M(search_rows,search_cols)
%    and replace the line "max_row = max_rows(max_col);" that follows it
%    with the two lines
%      max_row = search_rows(max_rows(max_col));
%      max_col = search_cols(max_col);
%    Only the search of xcorr_tile_M is changed. The search of xcorr_tile
%    before it stays as it is.

% Convert the tile offsets from pixels of primary_img_all to pixels of the
% SLC images
if exist('row_offsets','var') && exist('col_offsets','var')
  % row_offsets: estimated row offset for each tile in pixels of the SLC
  % images. Divide by coreg_os.
  row_offsets = row_offsets/coreg_os;

  % col_offsets: estimated column offset for each tile in pixels of the
  % SLC images. Divide by coreg_os.
  col_offsets = col_offsets/coreg_os;
end

% Replace the offsets of the tiles that have a bad cross correlation peak.
% Where the two images are not correlated (water, shadow, or a surface that
% changed between the two passes) the cross correlation has no real peak
% and the offset of the tile is a random value inside the search range.
% The true offsets change smoothly across the image, so a second order
% polynomial surface is fitted to the offsets of all the tiles and the
% offset of a tile that is more than offset_tol pixels away from the
% surface is replaced by the surface. (hw7_problem2 does not need this
% step because its images are correlated everywhere.)
if exist('row_offsets','var') && exist('col_offsets','var')
  % offset_tol: largest difference between the offset of a tile and the
  % fitted surface for a tile that is kept (pixels of the SLC images)
  offset_tol = sys.offset_tol;

  % row_tile_mesh: row of the center of each tile (same size as
  % row_offsets)
  % col_tile_mesh: column of the center of each tile (same size as
  % row_offsets)
  [col_tile_mesh,row_tile_mesh] = meshgrid(cols_tile,rows_tile);

  % R_fit: row of the center of each tile scaled to -1 to 1 (column vector)
  R_fit = 2*(row_tile_mesh(:) - mean(rows_tile)) / (rows_tile(end) - rows_tile(1));

  % C_fit: column of the center of each tile scaled to -1 to 1 (column
  % vector)
  C_fit = 2*(col_tile_mesh(:) - mean(cols_tile)) / (cols_tile(end) - cols_tile(1));

  % G_fit: least squares model matrix of the surface, one row per tile:
  %   [1 R C R^2 R*C C^2]
  G_fit = [ones(size(R_fit)) R_fit C_fit R_fit.^2 R_fit.*C_fit C_fit.^2];

  % tile_good: logical column vector that is true for the tiles that are
  % used in the fit. The first fit uses the tiles that are within
  % 3*offset_tol of the median offset of all the tiles.
  tile_good = abs(row_offsets(:) - median(row_offsets(:))) <= 3*offset_tol ...
    & abs(col_offsets(:) - median(col_offsets(:))) <= 3*offset_tol;

  % Fit the surface five times. Each fit leaves out the tiles that are far
  % from the surface of the fit before it.
  for fit_idx = 1:5
    % row_offsets_fit: fitted surface of the row offsets at every tile
    % (column vector)
    row_offsets_fit = G_fit * (G_fit(tile_good,:) \ row_offsets(tile_good));

    % col_offsets_fit: fitted surface of the column offsets at every tile
    % (column vector)
    col_offsets_fit = G_fit * (G_fit(tile_good,:) \ col_offsets(tile_good));

    tile_good = abs(row_offsets(:) - row_offsets_fit) <= offset_tol ...
      & abs(col_offsets(:) - col_offsets_fit) <= offset_tol;
  end

  row_offsets(~tile_good) = row_offsets_fit(~tile_good);
  col_offsets(~tile_good) = col_offsets_fit(~tile_good);

  fprintf('Coregistration: %d of %d tiles had a bad cross correlation peak and were replaced\n', ...
    sum(~tile_good), numel(tile_good));
end

%% 6. Interpolate tile offsets to every pixel in figure 10

% PASTE all of your hw7_problem2 section 8 "Interpolate tile offsets to
% every pixel" here (everything after the section heading). Change
% figure(12) to figure(10).

if isfield(truth,'row_offset') && exist('row_offset_full','var') && exist('col_offset_full','var')
  % The true offsets are only in the file for simulated data. The errors of
  % the estimated offsets are printed. Compare the errors of the two
  % methods (coreg_method).

  % row_offset_true: true row offset for every pixel in the output image
  % (Nr by Nc)
  row_offset_true = truth.row_offset(rows_out,cols_out);

  % col_offset_true: true column offset for every pixel in the output image
  % (Nr by Nc)
  col_offset_true = truth.col_offset(rows_out,cols_out);

  fprintf('Coregistration method: %s\n', coreg_method);
  fprintf('Row offset: true %.2f to %.2f rows, error mean %.3f, std %.3f rows\n', ...
    min(row_offset_true(:)), max(row_offset_true(:)), ...
    mean(row_offset_full(:) - row_offset_true(:)), std(row_offset_full(:) - row_offset_true(:)));
  fprintf('Column offset: true %.2f to %.2f columns, error mean %.3f, std %.3f columns\n', ...
    min(col_offset_true(:)), max(col_offset_true(:)), ...
    mean(col_offset_full(:) - col_offset_true(:)), std(col_offset_full(:) - col_offset_true(:)));
end

% The offsets are a second measurement of the baseline
% The range offset of a tile times the range bin spacing is r - r2, which
% is the same quantity that the interferometric phase measures (the phase
% is -4*pi/lambda_fc*(r2 - r)). So the offsets could be used like the
% phase: a baseline can be fitted to them (r - r2 is close to
% B_par = By*sin(theta) - Bz*cos(theta), and the along-track offsets give
% the along-track baseline) and, with a baseline, even a coarse DEM can be
% made from them. This is done in practice as a check of the nominal
% baseline, to find the constant of the unwrapped phase, to check or guide
% the phase unwrapping where the data are poor, and to connect areas that
% the phase unwrapping cannot connect. It is not done in this homework
% because it is not needed here and it is often not helpful:
% * An offset is measured to about 1/100 of a pixel. The phase measures the
% same range difference to a small fraction of a wavelength, which is one
% to two orders of magnitude better, so a DEM from the offsets is that much
% noisier than the DEM from the phase.
% * The offsets separate By from Bz only through the change of the look
% angle across the swath. A satellite swath spans a few degrees of look
% angle, so the perpendicular baseline B_perp, which sets the height scale
% of the DEM, is poorly determined (for the satellite data of hw9_problem3
% a fit of the range offsets gets B_par to about 1 m but B_perp is wrong by
% about 35%).

%% 7. Resample secondary image

% PASTE all of your hw7_problem2 section 9 "Resample secondary image" here
% (everything after the section heading).

%% 8. Primary and coregistered secondary image plots in figure 11, 12

if exist('primary_img','var') && exist('secondary_img_resampled','var')
  % The output region of the primary image and the coregistered secondary
  % image are plotted in consecutive figures. The speckle pattern is the
  % same in the two images when the coregistration worked.
  h_fig = figure(11); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(cols_out,rows_out,db(primary_img));
  h_axes = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Relative power (dB)');
  title('Primary image')
  xlabel('Column');
  ylabel('Row');

  h_fig = figure(12); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(cols_out,rows_out,db(secondary_img_resampled));
  h_axes(2) = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Relative power (dB)');
  title('Coregistered secondary image')
  xlabel('Column');
  ylabel('Row');

  linkaxes(h_axes);
end

%% 9. Interferogram, multilooking, and correlation in figure 13, 14, 15

% ifg_flat: flattened interferogram (Nr by Nc). Multiply the conjugate of
% primary_img by the coregistered secondary image element by element. Use
% the conj function. The flat earth phase is already removed because
% primary_img is the output region of the flattened primary image.
% HERE

% Nlooks_r: number of rows of the output image that are averaged for each
% pixel of the multilooked image (looks in range, odd)
Nlooks_r = sys.Nlooks_r;

% Nlooks_c: number of columns of the output image that are averaged for
% each pixel of the multilooked image (looks along-track, odd)
Nlooks_c = sys.Nlooks_c;

% Nr_ml_step: spacing in rows of the output image between neighboring
% pixels of the multilooked image. With a spacing of 1 the multilooked
% image has a pixel for every pixel of the output image (the look windows
% overlap). With a spacing of Nlooks_r the look windows do not overlap and
% the multilooked image is smaller.
Nr_ml_step = sys.Nr_ml_step;

% Nc_ml_step: spacing in columns of the output image between neighboring
% pixels of the multilooked image
Nc_ml_step = sys.Nc_ml_step;

% Hfilt_ml: Nlooks_r by Nlooks_c boxcar multilooking filter. Every element
% is 1/(Nlooks_r*Nlooks_c). Use the ones function.
Hfilt_ml = ones(Nlooks_r,Nlooks_c)/(Nlooks_r*Nlooks_c);

% rows_ml: row of the output image at the center of the look window of
% each row of the multilooked image. Column vector that starts at
% ceil(Nlooks_r/2), has a spacing of Nr_ml_step, and stops so that the last
% look window is inside the image (at or before Nr-floor(Nlooks_r/2)).
rows_ml = ( ceil(Nlooks_r/2) : Nr_ml_step : Nr-floor(Nlooks_r/2) ).';

% cols_ml: column of the output image at the center of the look window of
% each column of the multilooked image. Row vector. Same as rows_ml but
% with Nlooks_c, Nc_ml_step, and Nc.
cols_ml = ( ceil(Nlooks_c/2) : Nc_ml_step : Nc-floor(Nlooks_c/2) );

% Nr_ml: number of rows in the multilooked image
Nr_ml = length(rows_ml);

% Nc_ml: number of columns in the multilooked image
Nc_ml = length(cols_ml);

% select_fh: function handle that keeps the rows rows_ml and the columns
% cols_ml of an Nr by Nc image
select_fh = @(a) a(rows_ml,cols_ml);

% multilook_fh: function handle that multilooks an Nr by Nc image to an
% Nr_ml by Nc_ml image. The image is filtered with Hfilt_ml (the filter2
% function with the 'same' option), so that each pixel is the average of a
% window of Nlooks_r rows by Nlooks_c columns, and then the pixels at
% rows_ml and cols_ml are kept. The result is converted to double precision
% (the SLC images of a large data set are stored in single precision).
multilook_fh = @(a) select_fh(double(filter2(Hfilt_ml,a,'same')));

% ifg_ml: multilooked flattened interferogram (Nr_ml by Nc_ml). Use
% multilook_fh on ifg_flat. The interferogram is multilooked after it is
% flattened: the flat earth phase changes too fast from row to row to be
% averaged.
% HERE

% power1_ml: multilooked power of the primary image (Nr_ml by Nc_ml). Use
% multilook_fh on the magnitude squared of primary_img.
% HERE

% power2_ml: multilooked power of the coregistered secondary image (Nr_ml
% by Nc_ml). Same as power1_ml but with secondary_img_resampled.
% HERE

% cor: correlation (coherence) of the two images (Nr_ml by Nc_ml). It is
% the magnitude of the multilooked interferogram divided by the square root
% of the product of the two multilooked powers. It is between 0 and 1: it
% is 1 where the two images are the same except for a constant phase
% factor, exp(j*CONST), and it is low where they are different (noise, or a
% surface that changed between the two passes such as water).
% HERE

% r_ml: range from the primary pass to each row of the multilooked image
% (m). Nr_ml by 1 column vector. Use rows_ml to index r_out.
r_ml = r_out(rows_ml);

% x_ml: along-track position of each column of the multilooked image (m).
% 1 by Nc_ml row vector. Use cols_ml to index x_out.
x_ml = x_out(cols_ml);

% aperture_frac_ml: fractional position along the SAR aperture of each
% column of the multilooked image (1 by Nc_ml). Use cols_ml to index
% aperture_frac_out.
aperture_frac_ml = aperture_frac_out(cols_ml);

% phase_flat_ml: flat earth phase of each row of the multilooked image
% (radians). Nr_ml by 1. phase_flat is for the rows of the primary image
% and row rows_ml of the output image is row rows_out(rows_ml) of the
% primary image, so use rows_out(rows_ml) to index phase_flat.
if exist('phase_flat','var')
  phase_flat_ml = phase_flat(rows_out(rows_ml));
end

% gcp_rows: row of each ground control point in the multilooked image (row
% vector). The ground control points are given as pixels of the primary
% image. Row gcp_rows_img of the primary image is row
% gcp_rows_img - rows_out(1) + 1 of the output image. The nearest row of
% the multilooked image is used: subtract rows_ml(1), divide by Nr_ml_step,
% use the round function, and add 1.
gcp_rows = round((gcp_rows_img - rows_out(1) + 1 - rows_ml(1))/Nr_ml_step) + 1;

% gcp_cols: column of each ground control point in the multilooked image
% (row vector). Same as gcp_rows but with gcp_cols_img, cols_out, cols_ml,
% and Nc_ml_step.
gcp_cols = round((gcp_cols_img - cols_out(1) + 1 - cols_ml(1))/Nc_ml_step) + 1;

% z_true: true height of every pixel in the multilooked image (Nr_ml by
% Nc_ml, m). Use rows_out and cols_out to index z_true_img and then use
% multilook_fh. It is NaN where the true height is not known.
z_true = multilook_fh(z_true_img(rows_out,cols_out));

if exist('phase_true_img','var')
  % phase_true: true absolute phase of every pixel in the multilooked image
  % (Nr_ml by Nc_ml, radians). Same as z_true but with phase_true_img. Only
  % known for simulated data.
  phase_true = multilook_fh(phase_true_img(rows_out,cols_out));
end

% cor_min: correlation below which a pixel of the multilooked image is
% masked out. The phase is noise where the correlation is low (for example
% over water where the two different passes of the system would have
% captured completely uncorrelated wave scattering -- a good example of a
% temporal decorrelation of ~0). Tropical rain forest vegetation may be why
% the other regions have lower correlation.
cor_min = sys.cor_min;

% mask: logical image of the pixels of the multilooked image that are used
% in the results (Nr_ml by Nc_ml). The correlation is smoothed with a 9 by
% 9 boxcar filter (use the filter2 function with ones(9,9)/81 and the
% 'same' option) and compared with cor_min: a pixel is used when the
% smoothed correlation is greater than cor_min.
% HERE

% h_axes: axes handles of the figures of the multilooked image. The axes
% are linked so that zooming in one figure zooms all of the figures.
h_axes = gobjects(0);

if exist('ifg_flat','var')
  h_fig = figure(13); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(angle(ifg_flat));
  colormap(hsv(256));
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Phase (rad)');
  clim([-pi pi]);
  title('Flattened interferogram phase (single look)')
  xlabel('Column');
  ylabel('Row');
end

if exist('ifg_ml','var')
  h_fig = figure(14); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(angle(ifg_ml));
  h_axes(end+1) = gca;
  colormap(hsv(256));
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Phase (rad)');
  clim([-pi pi]);
  title('Multilooked flattened interferogram phase')
  xlabel('Column');
  ylabel('Row');
end

if exist('cor','var') && exist('mask','var')
  fprintf('Multilooked image: %d by %d, %d by %d looks, every %d rows and %d columns, correlation median %.3f, %d of %d pixels in the mask\n', ...
    Nr_ml, Nc_ml, Nlooks_r, Nlooks_c, Nr_ml_step, Nc_ml_step, median(cor(:),'omitnan'), sum(mask(:)), numel(mask));

  h_fig = figure(15); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(cor);
  h_axes(end+1) = gca;
  colormap(gray(256));
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Correlation');
  clim([0 1]);
  if any(~mask(:))
    % Edge of the mask
    hold on;
    contour(double(mask),[0.5 0.5],'r');
  end
  title('Correlation and the edge of the mask (red)')
  xlabel('Column');
  ylabel('Row');
end

if ~isempty(h_axes)
  linkaxes(h_axes);
end

%% 10. SNAPHU unwrap in figure 16

% Same as hw8_problem2 section 10 "SNAPHU unwrap" except:
% * The image is Nr_ml by Nc_ml instead of Nt by Nx.
% * snaphu_in is made from the multilooked flattened interferogram.
% * The output is left in radians and no ground control is applied here.

% fn_snaphu_in: snaphu input file name
fn_snaphu_in = fullfile(my_temp_dir,'hw9_snaphu_in.bin');

% fn_snaphu_out: snaphu output file name
fn_snaphu_out = fullfile(my_temp_dir,'hw9_snaphu_out.bin');

% snaphu_in: complex interferogram that is passed to snaphu (Nr_ml by
% Nc_ml). The magnitude is 1 and the angle is the angle of ifg_ml. Use the
% angle and exp functions.
% HERE

if exist('snaphu_in','var')
  % snaphu_in_interleaved: snaphu_in in snaphu's COMPLEX_DATA file format
  % (2*Nr_ml by Nc_ml). Each complex sample is written as its real part
  % followed by its imaginary part, in the order that the samples occur in
  % the matrix (down each column).
  snaphu_in_interleaved = reshape([real(snaphu_in(:)) imag(snaphu_in(:))].', [2*Nr_ml Nc_ml]);

  % Write the snaphu input file as 32-bit floats
  fid = fopen(fn_snaphu_in,'wb');
  fwrite(fid,snaphu_in_interleaved,'float32');
  fclose(fid);

  % cmd_str: command that runs snaphu. The inputs are the input file name,
  % the number of rows (Nr_ml), and the output file name. The double quotes
  % allow the paths to have spaces in them.
  cmd_str = sprintf('"%s" "%s" %d -o "%s"', snaphu_path, fn_snaphu_in, Nr_ml, fn_snaphu_out);
  fprintf('Running: %s\n', cmd_str);
  system(cmd_str);

  % snaphu_out: snaphu output in snaphu's ALT_LINE_DATA file format (Nr_ml
  % by 2*Nc_ml). The columns alternate between a column of the magnitude
  % image and a column of the unwrapped phase image (radians).
  fid = fopen(fn_snaphu_out,'rb');
  snaphu_out = fread(fid,[Nr_ml 2*Nc_ml],'float32');
  fclose(fid);
end

% phase_unw_flat: unwrapped phase of the flattened interferogram (Nr_ml by
% Nc_ml, radians). Use the colon operator to keep every second column of
% snaphu_out starting with column 2 (the unwrapped phase columns).
% HERE

if exist('phase_unw_flat','var')
  h_fig = figure(16); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(phase_unw_flat);
  h_axes(end+1) = gca;
  colormap(parula(256));
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Phase (rad)');
  title('Unwrapped phase of the flattened interferogram')
  xlabel('Column');
  ylabel('Row');
end

if ~isempty(h_axes)
  linkaxes(h_axes);
end

%% 11. Absolute phase from ground control in figure 17

% The ground control points are a table with one entry per point: gcp_rows
% and gcp_cols are the row and the column of the point in the multilooked
% image and gcp_z is its known height above the reference surface (m). All
% three are row vectors of the same length.

% phase_unw: unwrapped phase with the flat earth phase added back in (Nr_ml
% by Nc_ml, radians). Add phase_flat_ml to phase_unw_flat. The column
% vector expands automatically to every column.
% HERE

% gcp_idx: linear index of each ground control point in the multilooked
% image (row vector). Use the sub2ind function with the image size
% [Nr_ml Nc_ml], gcp_rows, and gcp_cols.
% HERE

% gcp_r: range from the primary pass to each ground control point (row
% vector, m). Use gcp_rows to index r_ml and transpose the result to a row
% vector.
% HERE

% Phase unwrapping only finds the relative phase: the unwrapped phase is
% the absolute phase plus an unknown constant. The true absolute phase of a
% pixel is never known in practice, so the constant is found from the first
% ground control point: its absolute phase is predicted from its known
% height and the nominal baseline. The nominal baseline has an error so the
% predicted phase has an error too. The baseline estimation absorbs this
% error because the same ground control point is used there.

% gcp1_theta: look angle from nadir to the first ground control point
% (radians). The point is at range gcp_r(1) and at its known height
% gcp_z(1). Use your hw9_look_angle function with gcp_r(1), gcp_z(1), H,
% and Re.
% HERE

% gcp1_r2: range from the nominal position of the secondary pass to the
% first ground control point (m). Relative to the primary pass, the point
% is at (y,z) = (gcp_r(1)*sin(gcp1_theta), -gcp_r(1)*cos(gcp1_theta)) and
% the secondary pass is at (y,z) = (By,Bz).
% HERE

% gcp1_phase: absolute interferometric phase of the first ground control
% point predicted from its known height and the nominal baseline (radians).
% This is the absolute phase equation with gcp1_r2 and gcp_r(1).
% HERE

% phase_abs: calculate the absolute phase (Nr_ml by Nc_ml, radians) by
% shifting the whole unwrapped phase image, phase_unw, so that the
% unwrapped phase at the first ground control point, phase_abs(gcp_idx(1)),
% is equal to the predicted phase, gcp1_phase.
% HERE

if exist('phase_true','var')
  % phase_abs_error: error of the absolute phase (Nr_ml by Nc_ml, radians).
  % Subtract phase_true from phase_abs. The true phase is only known for
  % simulated data.
  % HERE
end

if exist('phase_abs_error','var')
  % The error of the predicted phase of the first ground control point is
  % the same for every pixel, so an unwrapping error is a pixel that is
  % more than pi away from the median error.
  fprintf('Absolute phase: %d of %d pixels have an unwrapping error, error mean %.3f rad, std %.3f rad\n', ...
    sum(abs(phase_abs_error(:) - median(phase_abs_error(:))) > pi), numel(phase_abs_error), ...
    mean(phase_abs_error(:)), std(phase_abs_error(:)));
  fprintf('Absolute phase error at the ground control points (rad): %s\n', ...
    mat2str(phase_abs_error(gcp_idx),3));

  h_fig = figure(17); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(phase_abs_error);
  h_axes(end+1) = gca;
  colormap(parula(256));
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Phase (rad)');
  hold on;
  h_plot = plot(gcp_cols,gcp_rows,'rx','MarkerSize',12,'LineWidth',2);
  legend(h_plot,'Ground control points');
  title('Absolute phase error')
  xlabel('Column');
  ylabel('Row');
end

if ~isempty(h_axes)
  linkaxes(h_axes);
end

%% 12. Height with the nominal baseline in figure 18

% Your hw9_phase2dem function converts the absolute phase to the height
% above the reference surface of the earth and the ground range along the
% reference surface, for a flat earth (Re = Inf) or a spherical earth.

% z_nom: height of every pixel in the multilooked image using the nominal
% baseline (Nr_ml by Nc_ml, m)
% y_nom: cross-track position (ground range) of every pixel in the
% multilooked image using the nominal baseline (Nr_ml by Nc_ml, m)
% Use the hw9_phase2dem function with phase_abs, r_ml, lambda_fc, H, By,
% Bz, and Re.
% HERE

% z_nom_error: error of the height with the nominal baseline (Nr_ml by
% Nc_ml, m). Subtract z_true from z_nom.
% HERE

% gcp_z_nom: height of each ground control point using the nominal baseline
% (row vector, m). Use gcp_idx to index z_nom.
% HERE

if exist('gcp_z_nom','var')
  % The height of the first ground control point is equal to its known
  % height because the phase constant was set from this point with the
  % same baseline.
  fprintf('Height of the ground control points with the nominal baseline (m)\n');
  fprintf('  known %s\n', sprintf('%10.2f',gcp_z));
  fprintf('  InSAR %s\n', sprintf('%10.2f',gcp_z_nom));
end

if exist('z_nom','var') && exist('z_nom_error','var')
  % err_ok: logical image of the pixels whose height error is used (Nr_ml
  % by Nc_ml): the pixels that are in the mask and that have a true height
  % and a height
  err_ok = mask & ~isnan(z_nom_error);

  fprintf('Height error with the nominal baseline: mean %.3f m, std %.3f m, max abs %.3f m (%d pixels)\n', ...
    mean(z_nom_error(err_ok)), std(z_nom_error(err_ok)), max(abs(z_nom_error(err_ok))), sum(err_ok(:)));

  % The pixels that are not in the mask are transparent and they are not
  % used for the color limits
  h_fig = figure(18); set(h_fig,'WindowStyle','docked'); clf;
  subplot(1,3,1);
  imagesc(x_ml,r_ml,z_true,'AlphaData',mask & ~isnan(z_true));
  h_axes_z = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  title('True height')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');

  subplot(1,3,2);
  imagesc(x_ml,r_ml,z_nom,'AlphaData',mask & ~isnan(z_nom));
  h_axes_z(2) = gca;
  clim([min(z_nom(err_ok)) max(z_nom(err_ok))]);
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  title('Height, nominal baseline')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');

  subplot(1,3,3);
  imagesc(x_ml,r_ml,z_nom_error,'AlphaData',err_ok);
  h_axes_z(3) = gca;
  clim([min(z_nom_error(err_ok)) max(z_nom_error(err_ok))]);
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height error (m)');
  title('Height error, nominal baseline')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');

  linkaxes(h_axes_z);
end

%% 13. Baseline estimation in figure 19

% The baseline error is modeled as a first order polynomial in each
% dimension (y and z) along the SAR aperture. The four unknowns are
%   p = [By_start By_end Bz_start Bz_end]
% which are the cross-track baseline error at the start and at the end of
% the aperture and the vertical baseline error at the start and at the end
% of the aperture, all in units of wavelengths. For the simulated data the
% true answer is [By_err_lambda Bz_err_lambda].
%
% Since the baseline and height estimates are dependent on each other, an
% independent estimate of height (ground control points) is required to
% estimate the baseline.

% gcp_frac: fractional position along the SAR aperture of each ground
% control point (row vector). This is used to evaluate the polynomial for
% the baseline error. Use gcp_cols to index aperture_frac_ml.
% HERE

% gcp_phase_abs: measured absolute phase of each ground control point (row
% vector, radians). Use gcp_idx to index phase_abs.
% HERE

% cost_fh: function handle of the cost function. The input is the 1 by 4
% vector p and the output is the sum of the squared height errors at the
% ground control points (m^2). Make an anonymous function, @(p), that does
% three steps:
% 1. Cross-track baseline at each ground control point (row vector): By
%    plus lambda_fc times the first order polynomial
%    p(1) + (p(2)-p(1))*gcp_frac. The vertical baseline is the same but
%    with Bz, p(3), and p(4).
% 2. Use the hw9_phase2dem function with gcp_phase_abs, gcp_r, lambda_fc,
%    H, the two baselines from step 1, and Re to get the height of each
%    ground control point.
% 3. Subtract gcp_z, square each error, and use the sum function.
%
% Note that anonymous functions have to do everything in a single line of
% code. Since the final step is the sum of the squared errors, the
% anonymous function will have this form:
%
% cost_fh = @(p) sum( YOUR CODE )
%
% This is one of the reasons hw9_phase2dem is a function: its steps could
% not be written as a single line of code. Using an anonymous function is
% not required for the cost function -- we could just use a regular
% function too like hw9_costfunction. However, the functionalized form of
% hw9_phase2dem makes it possible to skip making another function and just
% use an anonymous function.
% HERE

% p_lb: lower bound of the search for each unknown, p(1:4) (1 by 4,
% wavelengths). Set p_lb(1:4) to -B_err_max_lambda.
% HERE

% p_ub: upper bound of the search for each unknown, p(1:4) (1 by 4,
% wavelengths). Set p_ub(1:4) to B_err_max_lambda.
% HERE

% pso_options: options for the particle swarm global optimization. The
% particle swarm stops when the cost function is below ObjectiveLimit,
% 1e-6 m^2 which is a 1 mm height error, and then the hybrid function
% fmincon refines the answer. The cost only gets that small when there are
% as many ground control points as unknowns (the simulated data has four of
% each). With more ground control points than unknowns the cost cannot
% reach zero: the particle swarm then stops when its best cost has stopped
% improving and fmincon refines that answer.
pso_options = optimoptions('particleswarm','HybridFcn',@fmincon, ...
  'ObjectiveLimit',1e-6,'Display','off');

% p_est: estimated baseline error [By_start By_end Bz_start Bz_end] (1 by
% 4, wavelengths)
% cost_min: value of the cost function at p_est (m^2)
% Use the particleswarm function from the Global Optimization Toolbox with
% two outputs. The inputs are cost_fh, the number of unknowns (4), p_lb,
% p_ub, and pso_options.
% HERE

% By_est: estimated cross-track baseline for each column of the multilooked
% image (1 by Nc_ml, m). Same as step 1 of cost_fh but with p_est and with
% aperture_frac_ml in place of gcp_frac since we want to calculate the
% baseline for all positions and not just the gcp positions.
% HERE

% Bz_est: estimated vertical baseline for each column of the multilooked
% image (1 by Nc_ml, m). Same as By_est but with Bz, p_est(3), and
% p_est(4).
% HERE

if exist('p_est','var') && exist('cost_min','var')
  fprintf('Baseline error  By start    By end  Bz start    Bz end (wavelengths)\n');
  if exist('By_err_lambda','var') && exist('Bz_err_lambda','var')
    % The true baseline error is only known for simulated data
    fprintf('  true        %10.3f%10.3f%10.3f%10.3f\n', By_err_lambda, Bz_err_lambda);
  end
  fprintf('  estimated   %10.3f%10.3f%10.3f%10.3f\n', p_est);
  fprintf('  estimated   %10.3f%10.3f%10.3f%10.3f (m)\n', p_est*lambda_fc);
  fprintf('Cost function: %.3g m^2 at the nominal baseline, %.3g m^2 at the estimate\n', ...
    cost_fh([0 0 0 0]), cost_min);
  % The cost is the sum of the squared height errors so the root mean
  % square (RMS) height error of the ground control points is the square
  % root of the cost divided by the number of points
  fprintf('RMS height error of the %d ground control points: %.3g m at the nominal baseline, %.3g m at the estimate\n', ...
    length(gcp_z), sqrt(cost_fh([0 0 0 0])/length(gcp_z)), sqrt(cost_min/length(gcp_z)));
end

if exist('By_est','var') && exist('Bz_est','var')
  % legend_str: cell array of the legend entries of the lines that are
  % plotted
  legend_str = {};

  h_fig = figure(19); set(h_fig,'WindowStyle','docked'); clf;
  if exist('By_err','var') && exist('Bz_err','var')
    % The true baseline error is only known for simulated data
    plot(x_img,By_err/lambda_fc,'LineWidth',2);
    hold on;
    plot(x_img,Bz_err/lambda_fc,'LineWidth',2);
    legend_str = {'By true','Bz true'};
  end
  plot(x_ml,(By_est-By)/lambda_fc,'k--','LineWidth',2);
  hold on;
  plot(x_ml,(Bz_est-Bz)/lambda_fc,'k:','LineWidth',2);
  legend_str(end+(1:2)) = {'By estimated','Bz estimated'};
  grid on;
  title('Baseline error of the secondary pass')
  xlabel('Along-track, x (m)');
  ylabel('Baseline error (wavelengths)');
  legend(legend_str,'Location','best');
end

%% 14. Height with the estimated baseline in figure 20, 21

% z_est: height of every pixel in the multilooked image using the estimated
% baseline (Nr_ml by Nc_ml, m)
% y_est: cross-track position (ground range) of every pixel in the
% multilooked image using the estimated baseline (Nr_ml by Nc_ml, m)
% Same as z_nom and y_nom (use the hw9_phase2dem function) but with By_est
% and Bz_est.
% HERE

% z_est_error: error of the height with the estimated baseline (Nr_ml by
% Nc_ml, m). Subtract z_true from z_est.
% HERE

% gcp_z_est: height of each ground control point using the estimated
% baseline (row vector, m). Use gcp_idx to index z_est.
% HERE

if exist('gcp_z_est','var') && exist('gcp_z_nom','var')
  % The height of each ground control point before and after the baseline
  % estimation. With as many ground control points as unknowns the
  % estimated baseline fits every point. With more points than unknowns the
  % differences that are left show how consistent the points and the
  % baseline model are.
  fprintf('Ground control point   row   col   known z   nominal baseline   estimated baseline (m)\n');
  % Loop through each of the ground control points
  for gcp_num = 1:length(gcp_z)
    fprintf('  %2d                 %5d %5d %9.2f %18.2f %20.2f\n', gcp_num, gcp_rows(gcp_num), ...
      gcp_cols(gcp_num), gcp_z(gcp_num), gcp_z_nom(gcp_num), gcp_z_est(gcp_num));
  end
end

if exist('z_est','var') && exist('z_est_error','var')
  % err_ok: logical image of the pixels whose height error is used (Nr_ml
  % by Nc_ml): the pixels that are in the mask and that have a true height
  % and a height
  err_ok = mask & ~isnan(z_est_error);

  fprintf('Height with the estimated baseline: minimum %.1f m, maximum %.1f m (pixels in the mask)\n', ...
    min(z_est(mask)), max(z_est(mask)));
  fprintf('Height error with the estimated baseline: mean %.3f m, std %.3f m, RMS %.3f m, max abs %.3f m (%d pixels)\n', ...
    mean(z_est_error(err_ok)), std(z_est_error(err_ok)), sqrt(mean(z_est_error(err_ok).^2)), ...
    max(abs(z_est_error(err_ok))), sum(err_ok(:)));

  % err_sort: height errors sorted from the smallest to the largest. They
  % are used to set the color limits of the error image so that a few
  % pixels with a large error do not set the color scale.
  err_sort = sort(z_est_error(err_ok));

  % The true DEM, the DEM, and the error of the DEM. The pixels that are
  % not in the mask are transparent.
  h_fig = figure(20); set(h_fig,'WindowStyle','docked'); clf;
  subplot(1,3,1);
  imagesc(x_ml,r_ml,z_true,'AlphaData',mask & ~isnan(z_true));
  h_axes_z = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  title('True height')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');

  subplot(1,3,2);
  imagesc(x_ml,r_ml,z_est,'AlphaData',mask & ~isnan(z_est));
  h_axes_z(2) = gca;
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  clim(get(h_axes_z(1),'CLim'));
  hold on;
  h_plot = plot(x_ml(gcp_cols),r_ml(gcp_rows),'rx','MarkerSize',10,'LineWidth',2);
  legend(h_plot,'Ground control points');
  title('Height, estimated baseline')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');

  subplot(1,3,3);
  imagesc(x_ml,r_ml,z_est_error,'AlphaData',err_ok);
  h_axes_z(3) = gca;
  % Color limits from the 1st to the 99th percentile of the errors
  clim(err_sort(round(1 + [0.01 0.99]*(length(err_sort)-1))).');
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height error (m)');
  title('Height error, estimated baseline')
  xlabel('Along-track, x (m)');
  ylabel('Range, r (m)');

  linkaxes(h_axes_z);
end

if exist('z_est','var') && exist('y_est','var')
  % rows_surf: rows of the multilooked image that are plotted in the
  % surface plot. A large image is decimated so that the surface has at
  % most about 500 points in each dimension (an image with less than 500
  % rows is not decimated).
  rows_surf = 1:ceil(Nr_ml/500):Nr_ml;

  % cols_surf: columns of the multilooked image that are plotted in the
  % surface plot
  cols_surf = 1:ceil(Nc_ml/500):Nc_ml;

  % z_surf: height that is plotted in the surface plot. The pixels that are
  % not in the mask are set to NaN so that they are not drawn.
  z_surf = z_est;
  z_surf(~mask) = NaN;

  % Digital elevation model in ground coordinates. Each pixel is plotted at
  % its along-track position and its estimated cross-track position.
  h_fig = figure(21); set(h_fig,'WindowStyle','docked'); clf;
  surf(repmat(x_ml(cols_surf),[length(rows_surf) 1]),y_est(rows_surf,cols_surf), ...
    z_surf(rows_surf,cols_surf),'EdgeColor','none');
  axis equal;
  view(-35,40);
  hcolor = colorbar;
  set(get(hcolor,'YLabel'),'String','Height (m)');
  title('Digital elevation model')
  xlabel('Along-track, x (m)');
  ylabel('Cross-track, y (m)');
  zlabel('Height, z (m)');
end

%% 15. SAR amplitude image with the DEM contours in figure 22

% amp_dB: multilooked amplitude of the primary image in dB (Nr_ml by
% Nc_ml). Use 10*log10 of power1_ml.
% HERE

% z_contour: height that is contoured (Nr_ml by Nc_ml, m). z_est is
% smoothed with a 5 by 5 boxcar filter so that the contour lines are not
% ragged. Use the filter2 function with ones(5,5)/25 and the 'same'
% option.
% HERE

if exist('amp_dB','var') && exist('z_contour','var') && exist('mask','var') ...
    && exist('gcp_rows','var') && exist('gcp_cols','var')
  % The pixels that are not in the mask are set to NaN so that no contour
  % is drawn there
  z_contour(~mask) = NaN;

  % amp_sort: amplitudes of the image sorted from the smallest to the
  % largest. They are used to set the color limits so that a few very
  % bright or very dark pixels do not set the color scale.
  amp_sort = sort(amp_dB(isfinite(amp_dB)));

  % z_range: [lowest highest] contoured height (m)
  z_range = [min(z_contour(:)) max(z_contour(:))];

  % contour_step: height difference between neighboring contour lines (m).
  % About 10 contour lines over the range of heights, rounded to 1, 2, or 5
  % times a power of ten.
  contour_step = 10^floor(log10(diff(z_range)/10));
  contour_step = contour_step * interp1([1 2 5 10],[1 2 5 10],diff(z_range)/10/contour_step,'next');

  % The SAR amplitude image with the contour lines of the DEM and the
  % ground control points
  h_fig = figure(22); set(h_fig,'WindowStyle','docked'); clf;
  imagesc(amp_dB);
  colormap(gray(256));
  % Color limits from the 2nd to the 98th percentile of the amplitudes
  clim(amp_sort(round(1 + [0.02 0.98]*(length(amp_sort)-1))).');
  hold on;
  [contour_matrix,h_contour] = contour(z_contour, ...
    contour_step*(ceil(z_range(1)/contour_step):floor(z_range(2)/contour_step)),'c');
  clabel(contour_matrix,h_contour,'Color','c','FontSize',8);
  h_plot = plot(gcp_cols,gcp_rows,'rx','MarkerSize',12,'LineWidth',2);
  legend([h_contour h_plot],sprintf('DEM contours every %g m',contour_step),'Ground control points');
  title('SAR amplitude image (primary) with the DEM contours')
  xlabel('Column');
  ylabel('Row');
end

% The check functions of hw9_look_angle and hw9_phase2dem call each
% function with test inputs. They are only called if they are on the path.
if exist('hw9_look_angle_check','file')
  hw9_look_angle_check;
end
if exist('hw9_phase2dem_check','file')
  hw9_phase2dem_check;
end

% The check function chooses its reference answers from the name of the
% data set (sys.name). It is only called if it is on the path.
if exist('hw9_problem2_check','file')
  hw9_problem2_check;
end
