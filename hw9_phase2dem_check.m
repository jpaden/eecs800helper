function results = hw9_phase2dem_check(varargin)
% results = hw9_phase2dem_check(...)
%
% Checks your function hw9_phase2dem.m. The function is called with the
% test inputs that are stored below and every element of each output is
% compared with a stored value.
%
% Usage
%   Save your completed hw9_phase2dem.m in the current folder or on the
%   path and call this function:
%     >> hw9_phase2dem_check
%
% Options (name/value pairs)
%   'func'   function handle of the function to check (default
%            @hw9_phase2dem). Use it to check a function that has
%            another name: hw9_phase2dem_check('func',@my_function)
%   'tol'    error allowed on each element of an output, in meters
%            (default 1e-3)
%
% Output
%   results  struct array, one element per test and output, with fields
%            test_num, test, output, max_err, status, note
%
% How the function is graded
%   * Each test is one call of the function. The size of each output must
%     match exactly and every element must be within the tolerance of its
%     stored value.
%   * An output must be real, and it must be NaN in exactly the elements
%     where the stored value is NaN.
%   * A call that stops with an error is reported as ERROR with the error
%     message. The check then goes on with the next test.
%   * No formulas are used or shown. Every input and every reference is a
%     plain number, so this function reveals nothing about how an answer is
%     derived.
%
% Tests (the inputs are phase, r, lambda, H, By, Bz, Re)
%   1. flat earth, phase is 3 by 4, r is 3 by 1, By and Bz are scalars
%   2. flat earth, By and Bz are 1 by 4 (Bz changes sign)
%   3. flat earth, every array input is 1 by 4 (as in the cost function)
%   4. flat earth, secondary pass above and behind the primary pass (By < 0)
%   5. spherical earth, phase is 3 by 4, r is 3 by 1, By and Bz are scalars
%   6. spherical earth, By and Bz are 1 by 4
%   7. flat earth, two pixels have no solution (their h and y must be NaN)
%
% Notes
%   * The reference was generated with the tests as distributed. Changing a
%     test input invalidates the comparison.

%% Options

opt = struct('func', [], 'tol', 1e-3);
valid_opts = fieldnames(opt);
if mod(numel(varargin),2) ~= 0
  error('hw9_phase2dem_check:badInput','Options must be name/value pairs.');
end
for arg_idx = 1:2:numel(varargin)
  if ~ismember(varargin{arg_idx}, valid_opts)
    error('hw9_phase2dem_check:badOption','Unknown option "%s". Valid options: %s.', ...
      varargin{arg_idx}, strjoin(valid_opts.',', '));
  end
  opt.(varargin{arg_idx}) = varargin{arg_idx+1};
end

%% Tests
% name: what the test exercises
% in:   inputs of the call (phase, r, lambda, H, By, Bz, Re)
% ref:  reference value of each output (h, y)

cases = struct('name',{},'in',{},'ref',{});
cases(end+1) = struct('name','flat earth, phase is 3 by 4, r is 3 by 1, By and Bz are scalars', ...
  'in',{{[256.847900145 241.012990393 250.249921124 265.245267725;291.138651162 304.011718154 308.062462219 299.844168154;338.31487037 345.302810893 332.786604548 340.102044588], ...
    [125;145;170], 0.03, 100, 1, 0, Inf}}, ...
  'ref',{{[1.5000000000279243 -1.9999999999097184 4.7748471843078732e-11 3.5000000000263043;-4.0000000001097504 0.49999999997427835 1.9999999999909477 -1.0000000001166569;-2.0868640149274142e-10 3.9999999998229043 -3.0000000002481499 1.0000000000419078], ...
    [76.959404883389652 72.256487598127933 75.000000000063665 79.452816186747441;101.03959619860507 105.47393042830481 106.86907878333295 104.03845442900638;137.4772708485234 140.29967925824349 135.24422353634509 138.19913169050051]}});
cases(end+1) = struct('name','flat earth, By and Bz are 1 by 4 (Bz changes sign)', ...
  'in',{{[262.999164175 249.244397341 235.16519553 265.027383435;299.616769201 312.966986374 293.378010323 296.610221539;350.254997944 354.57788144 318.490344548 332.917565859], ...
    [125;145;170], 0.03, 100, [1.05 1.02 0.98 0.95], [0.02 -0.01 0.03 -0.04], Inf}}, ...
  'ref',{{[1.5000000000697327 -2.0000000001046203 -1.0342660061724018e-10 3.5000000000774918;-4.0000000000200373 0.50000000008454037 2.0000000000334666 -1.0000000001922871;2.2794210963184014e-11 3.9999999998433253 -3.0000000001439275 0.99999999990771471], ...
    [76.959404883443156 72.256487597852811 74.999999999862098 79.452816186809613;101.03959619869742 105.47393042840882 106.86907878337193 104.03845442893297;137.47727084869177 140.29967925825747 135.24422353642447 138.19913169040436]}});
cases(end+1) = struct('name','flat earth, every array input is 1 by 4 (as in the cost function)', ...
  'in',{{[262.999164175 294.894590191 304.952047976 336.802471993], ...
    [125 140 155 170], 0.03, 100, [1.05 1.02 0.98 0.95], [0.02 -0.01 0.03 -0.04], Inf}}, ...
  'ref',{{[1.5000000000697327 -2.0000000001359552 2.4570567802584264e-11 3.5000000000169109], ...
    [76.959404883443156 95.895776757750212 118.42719282329085 139.95624316193712]}});
cases(end+1) = struct('name','flat earth, secondary pass above and behind the primary pass (By < 0)', ...
  'in',{{[-374.60495609 -380.391103005 -377.140836693 -371.104674154;-358.20292424 -350.39176353 -347.716331026 -353.032331042;-323.755259596 -317.001585219 -328.734566708 -322.0788651], ...
    [125;145;170], 0.03, 100, -0.3, 0.9, Inf}}, ...
  'ref',{{[1.5000000000863736 -2.0000000000344329 -2.3648283331567654e-10 3.4999999999889013;-3.9999999997903899 0.49999999972315834 1.9999999998968576 -1.0000000002650893;9.163159120362252e-11 3.9999999998730118 -3.0000000001707008 1.0000000001424496], ...
    [76.959404883464472 72.256487597951889 74.999999999684675 79.452816186702009;101.03959619893384 105.47393042806789 106.86907878324668 104.03845442886227;137.47727084874185 140.29967925827779 135.24422353640406 138.19913169057253]}});
cases(end+1) = struct('name','spherical earth, phase is 3 by 4, r is 3 by 1, By and Bz are scalars', ...
  'in',{{[8060.155977655 8093.919357535 8130.311785699 8172.067394159;8467.050042441 8364.935589661 8385.58359266 8409.332822312;8647.064429121 8717.756065804 8747.414381066 8655.564919665], ...
    [845000;859000;873000], 0.236, 696000, 306.6, 16.1, 6378000}}, ...
  'ref',{{[-1.0151416063308716e-07 1199.9999999720603 2500.0000000745058 4000.0000000502914;3900.000000026077 20.000000033527613 799.99999996460974 1700.000000057742;59.999999952502549 2900.000000028871 4099.999999916181 399.99999999906868], ...
    [455088.97694208921 456697.66115772264 458430.16655300907 460416.13951423881;483090.92296582897 478182.43389370688 479175.98008471978 480318.10967299616;500590.45356291824 504021.84128449968 505459.49958333158 501003.41632077261]}});
cases(end+1) = struct('name','spherical earth, By and Bz are 1 by 4', ...
  'in',{{[7959.21876919 8008.738524248 8083.686641092 8142.592414668;8459.847399427 8341.391484511 8396.153202388 8432.470445624;8681.864719063 8775.534470815 8840.119258144 8733.863596286], ...
    [845000;859000;873000], 0.236, 696000, [357 356.5 356 355.5], [50.5 50 49 48.5], 6378000}}, ...
  'ref',{{[4.6566128730773926e-08 1200.0000000083819 2499.9999998863786 3999.9999999227002;3899.9999999888241 19.999999948777258 800.0000000372529 1700.0000001545995;60.000000144354999 2900.0000000223517 4100.0000000558794 399.99999993108213], ...
    [455088.97694228892 456697.66115777154 458430.16655275959 460416.13951406901;483090.92296578223 478182.43389359943 479175.98008481314 480318.10967311804;500590.45356315165 504021.84128449194 505459.49958349857 501003.41632069065]}});
cases(end+1) = struct('name','flat earth, two pixels have no solution (their h and y must be NaN)', ...
  'in',{{[256.847900145 241.012990393 250.249921124 265.245267725;291.138651162 -628.318530718 308.062462219 299.844168154;338.31487037 345.302810893 628.318530718 340.102044588], ...
    [125;145;170], 0.03, 100, 1, 0, Inf}}, ...
  'ref',{{[1.5000000000279243 -1.9999999999097184 4.7748471843078732e-11 3.5000000000263043;-4.0000000001097504 NaN 1.9999999999909477 -1.0000000001166569;-2.0868640149274142e-10 3.9999999998229043 NaN 1.0000000000419078], ...
    [76.959404883389652 72.256487598127933 75.000000000063665 79.452816186747441;101.03959619860507 NaN 106.86907878333295 104.03845442900638;137.4772708485234 140.29967925824349 NaN 138.19913169050051]}});

%% Function to check

% func_name: name of the function that is checked by default
func_name = 'hw9_phase2dem';
% out_names: names of the outputs of the function
out_names = {'h','y'};
% unit_str: unit of the outputs
unit_str = 'm';
% func_missing: true if no function handle was given and func_name is not
% a file on the path
func_missing = false;
if isempty(opt.func)
  if any(exist(func_name,'file') == [2 6])
    opt.func = str2func(func_name);
  else
    func_missing = true;
  end
end

%% Run the tests

fprintf('\n');
fprintf('==================================================================================\n');
fprintf(' EECS 800 %s -- function check\n', func_name);
fprintf(' Each test is one call of the function. Every element of each output is\n');
fprintf(' compared with a stored value. Tolerance: %.3g %s.\n', opt.tol, unit_str);
fprintf('==================================================================================\n');
fprintf('  %-7s %-9s %-14s %s\n', 'Output', 'Size', 'Max error', 'Status');
fprintf('----------------------------------------------------------------------------------\n');

results = struct('test_num',{},'test',{},'output',{},'max_err',{},'status',{},'note',{});
for case_idx = 1:numel(cases)
  fprintf('Test %d: %s\n', case_idx, cases(case_idx).name);

  % out: outputs of the call. err_msg: error message of the call.
  out = cell(1,numel(out_names));
  err_msg = '';
  if ~func_missing
    try
      [out{:}] = opt.func(cases(case_idx).in{:});
    catch ME
      err_msg = strtrim(regexprep(ME.message,'\s+',' '));
    end
  end

  for out_idx = 1:numel(out_names)
    ref = cases(case_idx).ref{out_idx};
    val = out{out_idx};
    max_err = NaN;
    note = '';
    size_txt = '-';
    if func_missing
      status = 'MISSING';
      note = sprintf('%s.m is not in the current folder or on the path', func_name);
    elseif ~isempty(err_msg)
      status = 'ERROR';
      note = err_msg;
    else
      size_txt = size_str(val);
      if ~isnumeric(val)
        status = 'FAIL';
        note = 'the output is not numeric';
      elseif ~isequal(size(val),size(ref))
        status = 'FAIL';
        note = sprintf('expected size %s', size_str(ref));
      elseif ~isreal(val)
        status = 'FAIL';
        note = 'the output is complex';
      elseif ~isequal(isnan(val),isnan(ref))
        status = 'FAIL';
        note = sprintf('NaN in %d elements, expected NaN in %d (and in the right elements)', ...
          nnz(isnan(val)), nnz(isnan(ref)));
      else
        val_err = abs(double(val(~isnan(ref))) - ref(~isnan(ref)));
        max_err = max([0; val_err(:)]);
        if max_err <= opt.tol
          status = 'PASS';
        else
          status = 'FAIL';
          note = sprintf('%d of %d elements are outside of the tolerance', ...
            nnz(val_err > opt.tol), numel(ref));
        end
      end
    end

    if isnan(max_err)
      err_txt = '-';
    else
      err_txt = sprintf('%.3g %s', max_err, unit_str);
    end
    fprintf('  %-7s %-9s %-14s %s', out_names{out_idx}, size_txt, err_txt, status);
    if ~isempty(note)
      fprintf('  (%s)', note);
    end
    fprintf('\n');

    results(end+1) = struct('test_num', case_idx, 'test', cases(case_idx).name, ...
      'output', out_names{out_idx}, 'max_err', max_err, 'status', status, 'note', note); %#ok<AGROW>
  end
end

%% Summary

n_pass = nnz(strcmp({results.status},'PASS'));
fprintf('----------------------------------------------------------------------------------\n');
fprintf(' Passed %d of %d   (failed %d, error %d, missing %d)\n', n_pass, numel(results), ...
  nnz(strcmp({results.status},'FAIL')), nnz(strcmp({results.status},'ERROR')), ...
  nnz(strcmp({results.status},'MISSING')));
fprintf('==================================================================================\n');
if n_pass == numel(results)
  fprintf(' Every output is within tolerance.\n\n');
else
  fprintf(' Tests still needing work:');
  fprintf(' %d', unique([results(~strcmp({results.status},'PASS')).test_num]));
  fprintf('\n\n');
end

end

function str = size_str(val)
% Size of an array as text, for example 3x4
str = sprintf('%dx', size(val));
str = str(1:end-1);
end
