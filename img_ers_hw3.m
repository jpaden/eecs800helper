% Script which creates ERS (European Remote Sensing satellite) yaml image
% file for hw3 problem 3
%
% Credit: the ERS raw data and the radar parameters were provided by Howard
% Zebker of Stanford University. The image parameters follow homework 4 of
% his course GP265/EE355 "Imaging Radar and Applications". The same credit
% is stored in img.credit.
%
% Not defined here: img.sigma_x. It is not in the yaml file or in the raw
% data file. Define it in your hw3 problem 3 script after the raw data file
% is loaded (see hw3_problem3_template.m).

sys_ers_hw3;

img = [];

img.name = 'ers';

% credit: who provided the raw data and the radar parameters
img.credit = sys.credit;

% beamwidth_fraction: fraction of the along-track beamwidth that is
% processed (Zebker's homework 4 uses 80%)
img.beamwidth_fraction = 0.8;

% sigma_x: desired along-track resolution (m) when the fraction
% img.beamwidth_fraction of the along-track beamwidth is processed. NOT
% DEFINED HERE: define img.sigma_x in your hw3 problem 3 script after the
% raw data file is loaded.

% The other fields of the simulated image file img_rds_hw3.yaml (img.dx,
% img.dr, img.L_sar, img.x, and img.r) are only used by the simulator.
% They are not defined for the ERS data.

fn_img = fullfile(sys.path_dir,'eecs800helper','img_ers_hw3.yaml');
yaml.dumpFile(fn_img, img,'block');
