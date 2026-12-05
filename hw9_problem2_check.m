function results = hw9_problem2_check(varargin)
% results = hw9_problem2_check(...)
%
% Checks the variables that the student was asked to supply in
% hw9_problem2.m (every "% HERE" entry in hw9_problem2_template.m and the
% code that is pasted from hw7_problem2). The same function checks
% hw9_problem3.m, which is hw9_problem2.m run on another SLC file.
%
% Usage
%   1) Run the student's hw9_problem2.m (or hw9_problem3.m) so that its
%      variables are left in the workspace.
%   2) Call this function from that same workspace:
%        >> hw9_problem2
%        >> hw9_problem2_check
%
% Options (name/value pairs)
%   'tol_pct'       percent error allowed on values and norms (default 1.0)
%   'tol_dB'        absolute error allowed on dB-valued answers (default
%                   0.1). No answer in this problem is graded in dB.
%   'tol_endpoint_pct'  percent error allowed on the first/last element of
%                   an array (default 10.0). Looser than 'tol_pct' on
%                   purpose: the endpoint test exists to catch a reversed or
%                   mis-started axis, not to re-grade the norm.
%   'tol_phase_deg' absolute error allowed, in degrees, on the phase of an
%                   array's coherent sum (default 0.5). Used for the complex
%                   arrays (the interferograms).
%   'show_expected' true -> also print reference values      (default false)
%                   Leave false when handing this to students so that they
%                   see how far off they are without being handed answers.
%   'workspace'     'caller' or 'base'                      (default 'caller')
%
% Output
%   results  struct array, one element per checked variable, with fields
%            section, name, kind, value, pct_err, status, note
%
% How answers are graded
%   * Scalars are compared to a stored value and reported as percent error.
%   * Vectors and matrices are compared on (a) their size, which must match
%     exactly, and (b) their Frobenius norm, reported as percent error.
%     The first and last elements are also compared, which catches a
%     reversed or mis-started axis that happens to carry the right norm.
%   * Complex arrays also get a phase check: the phase of the coherent sum
%     of all the elements, graded in degrees ('tol_phase_deg'). This catches
%     a conjugated array or a sign error in an exponent, which leave the
%     norm untouched.
%   * Vectors and matrices also get a sign check: the Frobenius norm of
%     angle(v), graded as percent error ('tol_pct'). For a real array
%     angle(v) is pi where an element is negative and 0 elsewhere, so this
%     catches a sign error that leaves the norm untouched.
%   * No formulas are used or shown. Every reference is a plain constant, so
%     this function reveals nothing about how an answer is derived.
%
% Notes
%   * The reference answers are chosen from the name of the data set,
%     sys.name, which section 2 loads from the SLC file: 'sim' is the file
%     that hw9_problem1 saves and 'maunaloa' is the satellite data of
%     hw9_problem3.
%   * The 'sim' reference assumes that the SLC file is correct. Get every
%     answer of hw9_problem1_check to pass first.
%   * The reference answers are for coreg_method = 'incoherent', which is
%     the method as distributed. With coreg_method = 'coherent' the answers
%     that depend on the coregistration are slightly different, so some of
%     them are reported as wrong. A note is printed in that case. Try the
%     script with coreg_method = 'coherent' as well: it must run to the end
%     and the height errors that it prints must be about the same.
%   * Section 4 (the coregistration setup) is given and it is not checked.
%   * Sections 5 to 7 are pasted from your hw7_problem2. They are checked
%     through A, the tile offsets, the interpolated offsets, and the
%     coregistered secondary image.
%   * The 'maunaloa' table is short. Most of that image cannot be checked
%     with a norm: the ocean and other areas with low correlation have
%     arbitrary values. The answers are checked through the flat earth
%     phase, the coregistration offsets, the ground control points, and the
%     baseline estimate. Some of its rows have a tighter tolerance because
%     their values are very large (ranges of hundreds of kilometers and
%     phases of thousands of radians).
%   * snaphu must be installed. Sections 11 to 16 depend on its output. The
%     reference was generated with snaphu v2.0.7 (the snaphu-win build).
%   * hw9_look_angle.m and hw9_phase2dem.m have their own check functions,
%     hw9_look_angle_check and hw9_phase2dem_check, which call them with
%     test inputs. Get those to pass first. Here the two functions are only
%     checked through theta_flat, gcp1_theta, z_nom, y_nom, z_est and y_est.
%   * rng(0) in section 1 must stay: the particle swarm in section 13 uses
%     random numbers and p_est is checked.
%   * cost_fh is a function handle so it is not checked. The cost function
%     is checked through p_est, By_est and Bz_est. cost_min is zero to
%     within rounding error for the simulated data so it is only checked for
%     the Mauna Loa data.
%   * phase_abs_error only exists for the simulated data, which has the
%     true phase.
%   * The reference was generated with the parameters and the SLC files as
%     distributed. Changing any of them invalidates the comparison.

%% Options

opt = struct('show_expected', false, 'tol_pct', 1.0, 'tol_endpoint_pct', 10.0, ...
  'tol_dB', 0.1, 'tol_phase_deg', 0.5, 'workspace', 'caller');
valid_opts = fieldnames(opt);
if mod(numel(varargin),2) ~= 0
  error('hw9_problem2_check:badInput','Options must be name/value pairs.');
end
for arg_idx = 1:2:numel(varargin)
  if ~ismember(varargin{arg_idx}, valid_opts)
    error('hw9_problem2_check:badOption','Unknown option "%s". Valid options: %s.', ...
      varargin{arg_idx}, strjoin(valid_opts.',', '));
  end
  opt.(varargin{arg_idx}) = varargin{arg_idx+1};
end

%% Data set
% The reference answers depend on the data set that was processed. The name
% of the data set is sys.name, which hw9_problem2 loads from the SLC file in
% section 2.

if ~evalin(opt.workspace, 'exist(''sys'',''var'')==1 && isstruct(sys) && isfield(sys,''name'')')
  error('hw9_problem2_check:noDataSet', ...
    ['The variable sys.name does not exist. Run hw9_problem2 first: its ' ...
    'section 2 loads sys from the SLC file.']);
end
data_name = evalin(opt.workspace, 'sys.name');

if evalin(opt.workspace, 'exist(''coreg_method'',''var'')==1') ...
    && ~strcmpi(evalin(opt.workspace, 'coreg_method'), 'incoherent')
  fprintf('\n NOTE: coreg_method is ''%s''. The reference answers are for\n', ...
    evalin(opt.workspace, 'coreg_method'));
  fprintf(' coreg_method = ''incoherent'', so the answers that depend on the\n');
  fprintf(' coregistration can be outside of the tolerance.\n');
end

%% Reference answers
% Columns: {section, name, kind, size, value/norm, first element, last element, alias, tol_pct, phase, angle_norm}
%   tol_pct (optional 9th column) overrides the 'tol_pct' option for that row;
%   leave it [] to use the option. Use it where a common mistake lands
%   inside the default tolerance.
%   phase (10th column) is angle(sum(v(:))) in radians for a complex array,
%   NaN for a real array or where the sum is ~0 (that test is then skipped),
%   and [] for a scalar. angle_norm (11th column) is norm(angle(v(:))) for
%   an array and [] for a scalar. Both are plain constants like every other
%   column.
%   kind 's' -> scalar,        value/norm is the signed value
%   kind 'a' -> vector/matrix, value/norm is the Frobenius norm

switch data_name
  case 'sim'
    % Simulated data: the SLC file that hw9_problem1 saves
    ref = { ...
      '3', 'theta_flat', 'a', [436 1], 17.1534929480692, 0.610865238198015, 0.959515773478463, '', [], NaN, 0;
      '3', 'y_flat', 'a', [436 1], 2304.35394345821, 70.020753820971, 142.688636036306, '', [], NaN, 0;
      '3', 'r2_flat', 'a', [436 1], 3094.50730646213, 121.506643678505, 173.423382454123, '', [], NaN, 0;
      '3', 'phase_flat', 'a', [436 1], 6102.56450250572, 229.697316562349, 329.150595193681, '', [], NaN, 0;
      '3', 'primary_img_flat', 'a', [436 436], 457.290249919585, 0.644216403877137 + 1.13747697596481i, -0.976422155550541 + 0.411572616392121i, '', [], -2.25360237953597, 791.406595886818;
      '5', 'A', 'a', [25 6], 23.7697286480094, 1, 4, '', [], NaN, 16.6237457641322;
      '5', 'row_offsets', 'a', [48 48], 276.832087082098, 5.31038954382053, 5.94758917050952, '', [], NaN, 0;
      '5', 'col_offsets', 'a', [48 48], 84.8564721309092, 2.67002492007549, 0.244892916782108, '', [], NaN, 35.6816334791518;
      '6', 'row_offsets_filt', 'a', [48 48], 276.836180939474, 5.31038954382053, 5.94758917050952, '', [], NaN, 0;
      '6', 'col_offsets_filt', 'a', [48 48], 84.8248702222028, 2.67002492007549, 0.244892916782108, '', [], NaN, 35.5430635052669;
      '6', 'row_offset_full', 'a', [336 336], 1939.68761047643, 5.31038954382053, 5.95494839323919, '', [], NaN, 0;
      '6', 'col_offset_full', 'a', [336 336], 587.716199746081, 2.67002492007549, 0.184825337551809, '', [], NaN, 256.593318228802;
      '7', 'secondary_img_resampled', 'a', [336 336], 330.680725698076, -0.604659698171485 + 0.740310061154987i, -0.438134335670212 - 0.703038478644787i, '', [], 2.02042697267892, 610.68156303796;
      '9', 'ifg_flat', 'a', [336 336], 462.915770835798, 0.977422706483233 - 0.210580142931796i, -0.573540579812625 + 0.0756872438520119i, '', [], -1.25084568040391, 607.959257711832;
      '9', 'ifg_ml', 'a', [334 334], 324.258348401879, 0.633343675758111 + 0.0785719803418499i, -0.809487934134963 + 0.757672588501934i, '', [], -1.27608225856929, 604.76247439017;
      '9', 'power1_ml', 'a', [334 334], 387.587846677456, 0.734143922709852, 1.31420444553378, '', [], NaN, 0;
      '9', 'power2_ml', 'a', [334 334], 342.107283232857, 0.721851869890454, 1.32676294424341, '', [], NaN, 0;
      '9', 'cor', 'a', [334 334], 294.875927357268, 0.876680543107436, 0.83966800101915, '', [], NaN, 0;
      '9', 'mask', 'a', [334 334], 334, 1, 1, '', [], NaN, 0;
      '10', 'snaphu_in', 'a', [334 334], 334, 0.992392385535487 + 0.12311520268101i, -0.730087048262909 + 0.683354155587534i, '', [], -1.37703198827526, 604.76247439017;
      '10', 'phase_unw_flat', 'a', [334 334], 8307.24624294462, 0.123428367078304, -41.5930557250977, '', [], NaN, 1032.46137600593;
      '11', 'phase_unw', 'a', [334 334], 90942.4890512606, 250.942432723985, 281.464062014886, '', [], NaN, 0;
      '11', 'gcp_idx', 'a', [1 4], 141520.500253497, 11726, 99496, '', [], NaN, 0;
      '11', 'gcp_r', 'a', [1 4], 297.860517580714, 132.390319431357, 163.808569029794, '', [], NaN, 0;
      '11', 'gcp1_theta', 's', [], 0.719972693276315, [], [], '', [], [], [];
      '11', 'gcp1_r2', 's', [], 131.733100700909, [], [], '', [], [], [];
      '11', 'gcp1_phase', 's', [], 264.466292072114, [], [], '', [], [], [];
      '11', 'phase_abs', 'a', [334 334], 92688.2828504514, 256.189309534107, 286.710938825007, '', [], NaN, 0;
      '11', 'phase_abs_error', 'a', [334 334], 349.458475055313, -1.1122842695022, -1.05609756445944, '', [], NaN, 1049.29194629899;
      '12', 'z_nom', 'a', [334 334], 2555.71971509178, 1.38963443135647, -17.7188173439144, '', [], NaN, 995.453676008168;
      '12', 'y_nom', 'a', [334 334], 34708.8999160813, 81.9115299776586, 120.035373271352, '', [], NaN, 0;
      '12', 'z_nom_error', 'a', [334 334], 2228.7078065126, 0.833168780004782, -16.5131406273287, '', [], NaN, 978.246754318166;
      '12', 'gcp_z_nom', 'a', [1 4], 17.5083103840826, 0.465815634045782, -15.1371363977969, '', [], NaN, 4.44288293815837;
      '13', 'gcp_frac', 'a', [1 4], 1.16540614764474, 0.197701149425287, 0.8, '', [], NaN, 0;
      '13', 'gcp_phase_abs', 'a', [1 4], 557.393886488161, 264.466292072114, 285.624194037513, '', [], NaN, 0;
      '13', 'p_lb', 'a', [1 4], 10, -5, -5, '', [], NaN, 6.28318530717959;
      '13', 'p_ub', 'a', [1 4], 10, 5, 5, '', [], NaN, 0;
      '13', 'p_est', 'a', [1 4], 3.75733114046003, 1.61939381335949, 1.20653951640057, '', [], NaN, 3.14159265358979;
      '13', 'By_est', 'a', [1 334], 17.8523656932401, 1.03315171593798, 0.919413730375473, '', [], NaN, 0;
      '13', 'Bz_est', 'a', [1 334], 0.478749542505859, 0.0164374903571612, 0.0348572339487104, '', [], NaN, 0;
      '14', 'z_est', 'a', [334 334], 537.258052194227, 0.556512948397739, -1.1325791646575, '', [], NaN, 933.756173741859;
      '14', 'y_est', 'a', [334 334], 36392.7214908734, 80.8980582207026, 134.307156267814, '', [], NaN, 0;
      '14', 'z_est_error', 'a', [334 334], 26.6606311266605, 4.7297046050998e-05, 0.0730975519282129, '', [], NaN, 827.68893957115;
      '14', 'gcp_z_est', 'a', [1 4], 2.91084326262885, 0.46581508726284, -1.5040767676871, '', [], NaN, 4.44288293815837;
      '15', 'amp_dB', 'a', [334 334], 500.6448610878, -1.3421879197557, 1.18662931936467, '', [], NaN, 688.890454297329;
      '15', 'z_contour', 'a', [334 334], 534.431505432082, 0.217396551730039, -0.409376644206406, '', [], NaN, 933.893570871684;
      };
  case 'maunaloa'
    % Mauna Loa satellite data of hw9_problem3
    ref = { ...
      '3', 'theta_flat', 'a', [3072 1], 32.6914967851034, 0.567823799410035, 0.610596507924744, '', 0.01, NaN, 0;
      '3', 'phase_flat', 'a', [3072 1], 463589.181981976, 8053.83829746355, 8654.67079878592, '', 0.01, NaN, 0;
      '5', 'row_offsets', 'a', [47 55], 855.319087065395, 16.0107729185192, 17.2645118580016, '', [], NaN, 0;
      '5', 'col_offsets', 'a', [47 55], 255.673672154258, -5.08129218119138, -5.1477536735579, '', [], NaN, 159.727666284886;
      '6', 'row_offset_full', 'a', [2972 3504], 54311.3474998805, 16.0107729185192, 17.1887767509786, '', [], NaN, 0;
      '6', 'col_offset_full', 'a', [2972 3504], 16230.1032393993, -4.94900316114602, -5.07426230405893, '', [], NaN, 10138.0942408942;
      '11', 'gcp_idx', 'a', [1 13], 2001826.20657888, 118519, 591489, '', [], NaN, 0;
      '11', 'gcp_r', 'a', [1 13], 3106722.12929447, 865144.518629711, 858118.132895328, '', [], NaN, 0;
      '11', 'gcp1_phase', 's', [], 8490.38098755533, [], [], '', 0.01, [], [];
      '12', 'gcp_z_nom', 'a', [1 13], 7810.68843575588, 44.0000000111759, 1408.95849412493, '', [], NaN, [];
      '13', 'p_est', 'a', [1 4], 358.883523274708, 213.992412023483, 136.868957398904, '', [], NaN, 0;
      '13', 'cost_min', 's', [], 6151.19387191918, [], [], '', [], [], [];
      '13', 'By_est', 'a', [1 1168], 12175.6517684751, 357.074657660362, 355.450849942465, '', [], NaN, 0;
      '13', 'Bz_est', 'a', [1 1168], 1692.01285299764, 50.607515047623, 48.4018445179376, '', [], NaN, 0;
      '14', 'gcp_z_est', 'a', [1 13], 6583.26408829776, 40.0752587066963, 1554.57527994178, '', [], NaN, [];
      };
  otherwise
    error('hw9_problem2_check:unknownDataSet', ...
      'There are no reference answers for the data set "%s".', data_name);
end

%% Snapshot the variables of interest
% This has to happen here, in the top-level function, because
% evalin('caller',...) is relative to whoever called THIS function. Doing it
% inside a local function would look at the wrong workspace. MATLAB shares
% array storage on assignment, so this does not duplicate the large arrays.

n_ref = size(ref,1);
found = false(n_ref,1);
used  = cell(n_ref,1);
vals  = cell(n_ref,1);
for idx = 1:n_ref
  for cand = ref(idx,[2 8])            % primary name first, then the alias
    nm = cand{1};
    if isempty(nm)
      continue
    end
    % A dotted name such as sys.vel is a field of a struct variable, so test
    % that the struct itself is a variable and then let the field lookup fail
    % harmlessly if the student never assigned it.
    if ~evalin(opt.workspace, sprintf('exist(''%s'',''var'')==1', strtok(nm,'.')))
      continue
    end
    try
      vals{idx} = evalin(opt.workspace, nm);
    catch
      continue
    end
    found(idx) = true;
    used{idx}  = nm;
    break
  end
end

res = run_check(ref, opt, sprintf('hw9 problem 2, data set "%s"', data_name), found, used, vals);
if nargout > 0
  results = res;   % only return when asked, so "ans" is not echoed
end

end

% =========================================================================
% Shared comparison engine
% This block is byte-identical in every hwN_problemM_check function. Keep it
% that way: fix a bug in one, copy it to all.
% =========================================================================

function results = run_check(ref, opt, title_str, found, used, vals)

results = struct('section', {}, 'name', {}, 'kind', {}, 'value', {}, ...
  'pct_err', {}, 'phase_err_deg', {}, 'angle_norm_pct', {}, 'status', {}, 'note', {});
n_pass = 0;
n_fail = 0;
n_absent = 0;

fprintf('\n');
fprintf('==================================================================================\n');
fprintf(' EECS 800 %s -- answer check\n', title_str);
fprintf(' Tolerance: %.3g%% on values and norms', opt.tol_pct);
if any(strcmp(ref(:,3),'d'))
  fprintf(', %.3g dB on dB values', opt.tol_dB);
end
if size(ref,2) >= 10 && any(cellfun(@(c) ~isempty(c) && ~isnan(c), ref(:,10)))
  fprintf(', %.3g deg on the phase of an array''s sum', opt.tol_phase_deg);
end
fprintf('.\n');
if size(ref,2) >= 9
  tight = find(~cellfun(@isempty, ref(:,9))).';
  if ~isempty(tight)
    fprintf(' Tighter tolerance on:');
    for idx = tight
      fprintf(' %s (%.3g%%)', ref{idx,2}, ref{idx,9});
    end
    fprintf('.\n');
  end
end
fprintf(' Scalars show their value; arrays show their Frobenius norm.\n');
fprintf('==================================================================================\n');
if opt.show_expected
  fprintf('%-5s %-14s %-12s %15s %15s %10s  %s\n', ...
    'Sec', 'Variable', 'Size', 'Value/Norm', 'Expected', '%Err', 'Status');
else
  fprintf('%-5s %-14s %-12s %15s %10s  %s\n', ...
    'Sec', 'Variable', 'Size', 'Value/Norm', '%Err', 'Status');
end
fprintf('----------------------------------------------------------------------------------\n');

for idx = 1:size(ref,1)

  sec    = ref{idx,1};
  name   = ref{idx,2};
  kind   = ref{idx,3};
  e_size = ref{idx,4};
  e_val  = ref{idx,5};
  e_frst = ref{idx,6};
  e_last = ref{idx,7};
  tol    = opt.tol_pct;             % per-row override in optional column 9
  if size(ref,2) >= 9 && ~isempty(ref{idx,9})
    tol = ref{idx,9};
  end

  note     = '';
  pct      = NaN;
  ph_err   = NaN;
  an_pct   = NaN;
  shown    = NaN;
  size_str = '--';
  val      = [];

  if ~found(idx)
    status   = 'MISSING';
    n_absent = n_absent + 1;

  else
    val = vals{idx};
    if ~strcmp(used{idx}, name)
      note = sprintf('found as "%s"', used{idx});
    end

    % ---- sanity checks on what the student produced ----------------------
    if ~(isnumeric(val) || islogical(val)) || isempty(val)
      status = 'INVALID';
      note   = add_note(note, 'not a non-empty numeric value');
      n_fail = n_fail + 1;

    else
      val      = double(val);
      size_str = size2str(size(val));

      if ~all(isfinite(val(:)))
        status = 'INVALID';
        note   = add_note(note, sprintf('contains %d NaN/Inf element(s)', ...
          sum(~isfinite(val(:)))));
        n_fail = n_fail + 1;

      elseif strcmp(kind,'s') || strcmp(kind,'d')
        % ---- scalar, graded linearly ('s') or in dB ('d') ------------------
        if ~isscalar(val)
          note = add_note(note, sprintf('expected a scalar, got %s; used element 1', size_str));
          val  = val(1);
        end
        if ~isreal(val)
          note = add_note(note, 'complex, used real part');
          val  = real(val);
        end
        shown = val;
        pct   = 100*abs(val - e_val)/abs(e_val);

        if strcmp(kind,'d')
          db_err = abs(val - e_val);
          ok     = db_err <= opt.tol_dB;
        else
          db_err = NaN;
          ok     = pct <= tol;
        end

        if ok
          status = 'PASS';
          n_pass = n_pass + 1;
        else
          status = 'FAIL';
          n_fail = n_fail + 1;
          if strcmp(kind,'d')
            note = add_note(note, sprintf('off by %.4g dB', db_err));
          else
            note = add_note(note, ratio_hint(val, e_val, tol));
          end
        end

      else
        % ---- vector / matrix -----------------------------------------------
        fro   = norm(val(:));
        shown = fro;
        pct   = 100*abs(fro - e_val)/abs(e_val);
        ok    = true;

        if ~isequal(size(val), e_size)
          ok = false;
          if isequal(size(val), fliplr(e_size))
            note = add_note(note, 'size mismatch: it is transposed');
          elseif opt.show_expected
            note = add_note(note, sprintf('size mismatch: expected %s', size2str(e_size)));
          else
            note = add_note(note, 'size mismatch');
          end
        end

        if pct > tol
          ok   = false;
          note = add_note(note, ['norm ' ratio_hint(fro, e_val, tol)]);
        end

        % endpoints catch a reversed or mis-started axis with the right norm
        if isequal(size(val), e_size)
          [ok_f, pct_f] = endpoint_ok(val(1),   e_frst, e_val, opt.tol_endpoint_pct);
          [ok_l, pct_l] = endpoint_ok(val(end), e_last, e_val, opt.tol_endpoint_pct);
          if ~ok_f
            ok   = false;
            note = add_note(note, endpoint_note('first', pct_f));
          end
          if ~ok_l
            ok   = false;
            note = add_note(note, endpoint_note('last', pct_l));
          end
          if ~ok_f && ~ok_l && pct <= tol
            note = add_note(note, 'norm is right, so check order/orientation');
          end
        end

        % phase of the coherent sum catches a conjugated array or a sign
        % error in an exponent, which leave the norm (and zero endpoints)
        % untouched. Skipped (NaN) where the reference sum is numerically
        % zero, e.g. a symmetric axis, or for a real-valued array.
        if size(ref,2) >= 10 && ~isempty(ref{idx,10}) && ~isnan(ref{idx,10})
          e_ph  = ref{idx,10};
          v_sum = sum(val(:));
          if abs(v_sum) <= 1e-9*sqrt(numel(val))*fro
            ok   = false;
            note = add_note(note, 'coherent sum is ~0 so its phase is undefined');
          else
            ph_err = wrap_deg(180/pi*(angle(v_sum) - e_ph));
            if abs(ph_err) > opt.tol_phase_deg
              ok   = false;
              note = add_note(note, sprintf('phase of sum off by %.4g deg', ph_err));
              if abs(wrap_deg(180/pi*(-angle(v_sum) - e_ph))) <= opt.tol_phase_deg
                note = add_note(note, 'looks conjugated');
              end
            end
          end
        end

        % norm of the element phases: a second phase statistic that does
        % not depend on the sum being well conditioned. A reference of zero
        % means every element is real and non-negative.
        if size(ref,2) >= 11 && ~isempty(ref{idx,11})
          e_an = ref{idx,11};
          an   = norm(angle(val(:)));
          if abs(e_an) > 1e-9
            an_pct = 100*abs(an - e_an)/abs(e_an);
            an_ok  = an_pct <= tol;
          else
            an_ok  = an <= 1e-6;
          end
          if ~an_ok
            ok = false;
            if abs(e_an) > 1e-9
              note = add_note(note, sprintf('angle norm off by %.4g%%', an_pct));
            else
              note = add_note(note, 'angle norm should be zero (all elements real and non-negative)');
            end
          end
        end

        if ok
          status = 'PASS';
          n_pass = n_pass + 1;
        else
          status = 'FAIL';
          n_fail = n_fail + 1;
        end
      end
    end
  end

  print_row(opt, sec, name, size_str, shown, e_val, pct, status, note);

  results(end+1).section = sec; %#ok<AGROW>
  results(end).name      = name;
  results(end).kind      = kind;
  results(end).value     = shown;
  results(end).pct_err   = pct;
  results(end).phase_err_deg  = ph_err;
  results(end).angle_norm_pct = an_pct;
  results(end).status    = status;
  results(end).note      = note;

end

n_total = size(ref,1);
fprintf('----------------------------------------------------------------------------------\n');
fprintf(' Passed %d of %d   (failed %d, missing %d)   score %.1f%%\n', ...
  n_pass, n_total, n_fail, n_absent, 100*n_pass/n_total);
fprintf('==================================================================================\n');
if n_pass < n_total
  bad = unique({results(~strcmp({results.status},'PASS')).section});
  fprintf(' Sections still needing work:');
  fprintf(' %s', bad{:});
  fprintf('\n\n');
else
  fprintf(' All answers are within tolerance.\n\n');
end

end

% -------------------------------------------------------------------------

function [ok, pct] = endpoint_ok(v, e, fro_ref, tol_pct)
% Compare one endpoint. When the reference endpoint is (numerically) zero a
% percent error is meaningless, so require the student's to be small too.
if abs(e) > 1e-9*abs(fro_ref)
  pct = 100*abs(v - e)/abs(e);
  ok  = pct <= tol_pct;
else
  pct = NaN;
  ok  = abs(v) <= 1e-6*abs(fro_ref);
end
end

% -------------------------------------------------------------------------

function str = endpoint_note(which_end, pct)
if isnan(pct)
  str = sprintf('%s element should be zero', which_end);
else
  str = sprintf('%s element off by %.4g%%', which_end, pct);
end
end

% -------------------------------------------------------------------------

function d = wrap_deg(d)
% Wrap a difference in degrees to (-180, 180].
d = mod(d + 180, 360) - 180;
end

% -------------------------------------------------------------------------

function str = ratio_hint(v, e, tol_pct)
% Formula-free diagnostic: a sign flip, or the plain ratio.
if 100*abs(v + e)/abs(e) <= tol_pct
  str = 'sign is flipped';
else
  str = sprintf('student/expected = %.6g', v/e);
end
end

% -------------------------------------------------------------------------

function note = add_note(note, str)
if isempty(note)
  note = str;
else
  note = [note '; ' str];
end
end

% -------------------------------------------------------------------------

function str = size2str(sz)
str = strjoin(arrayfun(@(x) sprintf('%d',x), sz, 'UniformOutput', false), 'x');
end

% -------------------------------------------------------------------------

function print_row(opt, sec, name, size_str, shown, expected, pct, status, note)
if isnan(shown)
  val_str = '--';
else
  val_str = sprintf('%.6g', shown);
end
if isnan(pct)
  pct_str = '--';
else
  pct_str = sprintf('%.4g', pct);
end
if opt.show_expected
  fprintf('%-5s %-14s %-12s %15s %15s %10s  %s', sec, name, size_str, val_str, ...
    sprintf('%.6g', expected), pct_str, status);
else
  fprintf('%-5s %-14s %-12s %15s %10s  %s', sec, name, size_str, val_str, pct_str, status);
end
if ~isempty(note)
  fprintf('  (%s)', note);
end
fprintf('\n');
end
