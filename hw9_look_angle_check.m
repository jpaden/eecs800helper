function results = hw9_look_angle_check(varargin)
% results = hw9_look_angle_check(...)
%
% Checks your function hw9_look_angle.m. The function is called with the
% test inputs that are stored below and every element of each output is
% compared with a stored value.
%
% Usage
%   Save your completed hw9_look_angle.m in the current folder or on the
%   path and call this function:
%     >> hw9_look_angle_check
%
% Options (name/value pairs)
%   'func'   function handle of the function to check (default
%            @hw9_look_angle). Use it to check a function that has
%            another name: hw9_look_angle_check('func',@my_function)
%   'tol'    error allowed on each element of an output, in radians
%            (default 1e-9)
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
% Tests (the inputs are r, h, H, Re)
%   1. flat earth, one point
%   2. flat earth, r is 4 by 1 and h is 1 by 3
%   3. spherical earth, r is 3 by 1 and h is 0
%   4. spherical earth, r is 3 by 1 and h is 3 by 2
%   5. spherical earth, low antenna (H = 100 m)
%
% Notes
%   * The reference was generated with the tests as distributed. Changing a
%     test input invalidates the comparison.

%% Options

opt = struct('func', [], 'tol', 1e-9);
valid_opts = fieldnames(opt);
if mod(numel(varargin),2) ~= 0
  error('hw9_look_angle_check:badInput','Options must be name/value pairs.');
end
for arg_idx = 1:2:numel(varargin)
  if ~ismember(varargin{arg_idx}, valid_opts)
    error('hw9_look_angle_check:badOption','Unknown option "%s". Valid options: %s.', ...
      varargin{arg_idx}, strjoin(valid_opts.',', '));
  end
  opt.(varargin{arg_idx}) = varargin{arg_idx+1};
end

%% Tests
% name: what the test exercises
% in:   inputs of the call (r, h, H, Re)
% ref:  reference value of each output (theta)

cases = struct('name',{},'in',{},'ref',{});
cases(end+1) = struct('name','flat earth, one point', ...
  'in',{{150, 2, 100, Inf}}, ...
  'ref',{{0.8588172718823295}});
cases(end+1) = struct('name','flat earth, r is 4 by 1 and h is 1 by 3', ...
  'in',{{[125;140;155;170], [-3 0 4], 100, Inf}}, ...
  'ref',{{[0.6023613440351832 0.6435011087932843 0.6950838543297725;0.7440756290088386 0.7751933733103613 0.8152117451524294;0.8439502102258353 0.8695619622118279 0.9028756353274712;0.9199218224956903 0.9419214012998448 0.9707194966868449]}});
cases(end+1) = struct('name','spherical earth, r is 3 by 1 and h is 0', ...
  'in',{{[845000;859000;873000], 0, 696000, 6378000}}, ...
  'ref',{{[0.5681931232879027;0.5897128372677909;0.6098471873532394]}});
cases(end+1) = struct('name','spherical earth, r is 3 by 1 and h is 3 by 2', ...
  'in',{{[845000.25;859000.5;873000.75], [0 4000.5;-20.25 1500;300 2500.75], 696000, 6378000}}, ...
  'ref',{{[0.5681935210325932 0.5760798002614848;0.5896753599419647 0.5925389944886422;0.6103889966975086 0.6143440306738699]}});
cases(end+1) = struct('name','spherical earth, low antenna (H = 100 m)', ...
  'in',{{[125;170], [0 2], 100, 6378000}}, ...
  'ref',{{[0.6434952292763454 0.669706685997707;0.9419106239672757 0.9563827033405176]}});

%% Function to check

% func_name: name of the function that is checked by default
func_name = 'hw9_look_angle';
% out_names: names of the outputs of the function
out_names = {'theta'};
% unit_str: unit of the outputs
unit_str = 'rad';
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
