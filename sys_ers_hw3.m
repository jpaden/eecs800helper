% Script which creates ERS (European Remote Sensing satellite) yaml system
% file for hw3 problem 3
%
% Credit: the ERS raw data file ersdata.hw3 and the radar parameters were
% provided by Howard Zebker of Stanford University. They are from homework
% 3 and homework 4 of his course GP265/EE355 "Imaging Radar and
% Applications". The same credit is stored in sys.credit so that it stays
% with the yaml file and with the raw data file raw_ers_hw3.mat.
%
% The hw3 SAR processor assumes a straight and level flight path over a
% flat earth. The values of sys.vel, sys.altitude, and sys.inc_angle must
% be chosen so that this model matches the curved orbit over the curved
% earth:
% * sys.vel is the effective velocity (not the platform velocity)
% * sys.altitude/cos(sys.inc_angle) is the range to the middle of the swath
%
% Not defined here: sys.vel. It is not in the yaml file or in the raw data
% file. Define it in your hw3 problem 3 script after the raw data file is
% loaded (see hw3_problem3_template.m).

% c: speed of light in free-space (m/s)
c = 2.997924580003452e+08;

sys = [];
sys.name = 'ers';

% credit: who provided the raw data and the radar parameters
sys.credit = ['ERS raw data file ersdata.hw3 and radar parameters provided by Howard Zebker, ' ...
  'Stanford University, from homework 3 and homework 4 of his course GP265/EE355 ' ...
  '"Imaging Radar and Applications".'];

% =========================================================================
% Parameters given in Zebker's homework 4
% =========================================================================
sys.Kr = 4.189166e11; % Kr: fast time chirp rate (Hz/sec)
sys.Tpd = 37.12e-6; % Tpd: pulse duration (uncompressed)
sys.fs = 18.96e6; % fs: complex baseband sampling frequency
sys.f_prf = 1679.9; % f_prf: pulse repetition frequency
sys.lambda_fc = 0.0566; % lambda_fc: wavelength at center frequency (m)
sys.r0 = 830000; % r0: range of the first valid range bin (m)
sys.vel_platform = 7550; % vel_platform: platform (orbital) velocity (m/s)
sys.antenna_length = 10; % antenna_length: along-track antenna length (m)
sys.earth_radius = 6378e3; % earth_radius: radius of the earth (m)
sys.look_angle_deg = 23;
sys.look_angle = sys.look_angle_deg/180*pi; % look_angle: look angle at the radar from nadir to the middle of the swath

% =========================================================================
% Raw data file format given in Zebker's homework 3
% =========================================================================
sys.raw_record_bytes = 10218; % raw_record_bytes: number of bytes in each range line record
sys.raw_header_bytes = 412; % raw_header_bytes: number of header bytes at the start of each record
sys.raw_Nx = 10100; % raw_Nx: number of range lines (records) in the file
sys.raw_Nt = (sys.raw_record_bytes - sys.raw_header_bytes)/2; % raw_Nt: number of complex samples in each range line
sys.raw_iq_mean = 15.5; % raw_iq_mean: average value of the 5 bit I and Q samples

% =========================================================================
% Parameters derived from the given parameters
% =========================================================================
sys.fc = c/sys.lambda_fc; % fc: center frequency
sys.B = sys.Kr*sys.Tpd; % B: bandwidth

% r_ref: range to the middle of the recorded time window (m). The time
% origin is the center of the transmit pulse. The first time-sample is at
% 2*sys.r0/c - sys.Tpd/2 (the pulse from range sys.r0 starts there) and the
% middle of the window is half of the sys.raw_Nt samples later.
sys.r_ref = c/2 * (2*sys.r0/c - sys.Tpd/2 + sys.raw_Nt/2/sys.fs);

% vel: effective velocity (m/s). This is the velocity that makes the
% straight flight path range equation, R(eta) = sqrt(R0^2 + vel^2*eta^2),
% match the curved orbit. It is not the platform velocity
% sys.vel_platform. NOT DEFINED HERE: define sys.vel in your hw3 problem 3
% script after the raw data file is loaded.

% inc_angle: incidence angle at scene center. Found with the law of sines
% using the triangle formed by the center of the earth, the platform, and
% the middle of the swath. Larger than the look angle because the earth is
% curved.
sys.inc_angle = sys.look_angle + asin(sys.r_ref*sin(sys.look_angle)/sys.earth_radius);
sys.inc_angle_deg = sys.inc_angle*180/pi;

% altitude: altitude (z-axis) of radar above target ground plane. This is
% the flat earth equivalent altitude that gives the correct range to the
% middle of the swath: sys.r_ref = sys.altitude/cos(sys.inc_angle). It is
% not the orbit altitude.
sys.altitude = sys.r_ref*cos(sys.inc_angle);

sys.beta_x = sys.lambda_fc/sys.antenna_length; % beta_x: along-track beamdwidth of physical aperture
sys.beta_x_deg = sys.beta_x*180/pi;

% fasttime_fh: fast-time window function handle
sys.fasttime_fh = func2str(@(time_norm) tukeywin_cont(time_norm,0));

% slowtime_fh: slow-time (squint-angle/beam-pattern) window function handle
sys.slowtime_fh = func2str(@(eta_norm) tukeywin_cont(eta_norm,0));

% path_dir: root to processing source code
sys.path_dir = 'C:\git\eecs800\';
% temp_dir: store raw and processed files here
sys.temp_dir = 'C:\Temp\eecs800_sar_rds\';

addpath(fullfile(sys.path_dir));
addpath(fullfile(sys.path_dir,'eecs800helper'));

fn_sys = fullfile(sys.path_dir,'eecs800helper','sys_ers_hw3.yaml');
yaml.dumpFile(fn_sys, sys,'block');
