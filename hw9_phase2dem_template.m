function [h,y] = hw9_phase2dem_template(phase,r,lambda,H,By,Bz,Re)
% [h,y] = hw9_phase2dem_template(phase,r,lambda,H,By,Bz,Re)
%
% 2026 EECS 800 hw9 InSAR phase to height above a flat or spherical earth
%
% Template: save a copy of this file as hw9_phase2dem.m, change the
% function name on the first line to hw9_phase2dem, and replace each
% "% HERE" with code. Then run hw9_phase2dem_check, which calls your
% function with test inputs.
%
% Converts the absolute interferometric phase of each pixel into the height
% of the pixel above the reference surface of the earth and the ground
% range of the pixel along the reference surface. The reference surface is
% either a plane (flat earth, Re = Inf) or a sphere of radius Re. No far
% field approximation is used.
%
% The equations are in the InSAR lecture slides and the variable names
% follow the symbols of the slides:
% * "Interferometric Phase in Spatial Domain from Geometry": the phase of
%   the interferogram conj(primary) .* secondary as a function of the range
%   from each antenna to the pixel (R_1 is r and R_2 is r2).
% * "StereoSAR and Exact Interferogram Height": the pixel is where two
%   circles in the cross-track plane of the primary antenna intersect, a
%   circle of radius r centered on the primary antenna and a circle of
%   radius r2 centered on the secondary antenna. The slide gives the
%   baseline length B, the baseline angle theta_B (Btheta), the look angle
%   theta, and the height and ground range for a flat earth. They are the
%   local coordinates z_L and y_L of the pixel in this function. The slide
%   also explains why the along-track baseline can be ignored.
% * "Height on a spherical Earth": the local coordinates y_L and z_L, the
%   angle alpha at the center of the earth, and the height h and ground
%   range y for a spherical earth.
%
% The inputs can be arrays, so use the element by element operators .^ .*
% and ./
%
% Inputs (the inputs must have sizes that are compatible for element by
% element operations, for example phase is Nr by Nc, r is Nr by 1, and By
% and Bz are scalars or 1 by Nc)
%   phase   absolute interferometric phase of conj(primary) .* secondary
%           (radians)
%   r       range from the primary antenna to the pixel (m)
%   lambda  wavelength (m)
%   H       height of the primary antenna above the reference surface (m)
%   By      cross-track (y) baseline (m), position of the secondary antenna
%           relative to the primary antenna, positive toward the swath
%   Bz      vertical (z) baseline (m), position of the secondary antenna
%           relative to the primary antenna, positive up
%   Re      radius of the earth (m). Use Inf for a flat earth.
%
% Outputs
%   h       height of each pixel above the reference surface (m)
%   y       ground range of each pixel along the reference surface (m)

% r2: range from the secondary antenna to each pixel (m). Solve the
% interferometric phase equation of the slides for the range from the
% secondary antenna.
% HERE

% B: baseline length (m)
% HERE

% Btheta: baseline angle measured from the swathward horizontal and
% increasing upwards from there (radians). This is theta_B in the slides.
% Use atan2 so that the angle is in the correct quadrant (By can be
% negative).
% HERE

% theta: look angle to each pixel measured from nadir (radians)
% HERE

% no_solution: logical mask of the pixels that have no solution. The two
% range circles do not intersect when the baseline is shorter than the
% range difference r - r2. The argument of the inverse sine is then larger
% than 1 and theta is a complex number. This happens when a baseline that
% is far from the true baseline is tried in the baseline estimation. The
% look angle of these pixels is set to NaN so that their height and ground
% range are NaN. These three lines are given.
no_solution = imag(theta) ~= 0;
theta = real(theta);
theta(no_solution) = NaN;

% z_L: local height of each pixel (m). It is the height above the plane
% that touches the reference surface directly below the primary antenna
% (the local horizontal plane).
% HERE

% y_L: local cross-track position of each pixel (m). It is measured along
% the local horizontal plane from the point directly below the primary
% antenna.
% HERE

if isinf(Re)
  % h: height of each pixel above the reference surface (m). For a flat
  % earth the local horizontal plane is the reference surface.
  % HERE

  % y: ground range of each pixel along the reference surface (m)
  % HERE
else
  % alpha: angle at the center of the earth between the primary antenna and
  % the pixel (radians). Use atan2 as a good habit.
  % HERE

  % h: height of each pixel above the sphere (m). Read the note about
  % numerical precision on the slide: Re is much larger than z_L so use
  % hypot.
  % HERE

  % y: ground range (arc length) of each pixel along the sphere (m)
  % HERE
end

end
