function theta = hw9_look_angle_template(r,h,H,Re)
% theta = hw9_look_angle_template(r,h,H,Re)
%
% 2026 EECS 800 hw9 InSAR look angle from range and height
%
% Template: save a copy of this file as hw9_look_angle.m, change the
% function name on the first line to hw9_look_angle, and replace each
% "% HERE" with code. Then run hw9_look_angle_check, which calls your
% function with test inputs.
%
% Returns the look angle, measured from nadir at the antenna, to a point
% that is at range r from the antenna and at height h above the reference
% surface of the earth. The antenna is at height H above the reference
% surface. The reference surface is either a plane (flat earth, Re = Inf)
% or a sphere of radius Re.
%
% The equations are in the InSAR lecture slides and the variable names
% follow the symbols of the slides:
% * "StereoSAR and Exact Interferogram Height": the height h of a point as
%   a function of its range (R_1 is r) and its look angle theta for a flat
%   earth. Solve it for the look angle.
% * "Look angle for spherical Earth": the look angle for a spherical earth
%   from the triangle that the center of the earth, the antenna, and the
%   point form. Use the last equation of the slide: it keeps its precision
%   when H and h are much smaller than Re.
%
% The spherical earth equation becomes the flat earth equation as Re goes
% to infinity, but it cannot be evaluated with Re = Inf (Inf/Inf is NaN) so
% the two cases are separate. In both cases the point is at (y,z) =
% (r*sin(theta), -r*cos(theta)) relative to the antenna, where y is
% cross-track and pointing toward the swath and z is up along the local
% vertical at the antenna.
%
% The inputs can be arrays, so use the element by element operators .^ .*
% and ./
%
% Inputs (the inputs must have sizes that are compatible for element by
% element operations, for example r is Nr by 1 and h is a scalar)
%   r       range from the antenna to the point (m)
%   h       height of the point above the reference surface (m)
%   H       height of the antenna above the reference surface (m)
%   Re      radius of the earth (m). Use Inf for a flat earth.
%
% Outputs
%   theta   look angle to the point measured from nadir (radians)

if isinf(Re)
  % theta: look angle to the point for a flat earth (radians)
  % HERE
else
  % theta: look angle to the point for a spherical earth (radians)
  % HERE
end

end
