%% MFP Analysis + Manuscript Figures
% Requires: processDataForExperiment_zscored.m (in the same folder as this script), MATLAB R2019b or later and the
%           Statistics and Machine Learning Toolbox
%
% Sections
%   Data processing      aggregates z-scored photometry and behavior across mice and sessions
%   Shared definitions   data, trial groups and helper functions used by all figure sections
%   Figure 5, Figure 6, Supplementary Figures 8, 9, 10 and 11
%
% Raw data layout (one folder per protocol and mouse; three files per session):
%   basePath/<protocol>/<mouse>/experiment_###.mat         photometry signal and reference
%   basePath/<protocol>/<mouse>/experiment_###_bpod.mat    Bpod behavioral data
%   basePath/<protocol>/<mouse>/experiment_###_logAI.csv   analog inputs with trial TTLs
%
% The first run processes the raw data and saves the aggregated data (dataVars) to procFile.
% Later runs load procFile instead. Set reprocess = true to rebuild procFile from the raw
% data. Only the variables in dataVars are saved and loaded.

%% =====================================================================================
%% Data processing
%% =====================================================================================
%% -------------------- Parameters --------------------
clear;
close all;
set(groot, 'defaultFigureWindowStyle', 'normal');      % open each figure in its own window (MATLAB R2025a and later dock new figures by default)
scriptDir = fileparts(mfilename('fullpath'));          % folder containing this script and processDataForExperiment_zscored.m
if ~isempty(scriptDir), addpath(scriptDir); end
basePath  = '/path/to/data';                           % folder containing the raw data
procFile  = fullfile(basePath, 'mfp_processed.mat');   % aggregated data saved by this section
reprocess = false;                                     % true: always rebuild procFile from the raw data
protocols = {'test'};
mice      = {'m1', 'm2', 'm3', 'm4', 'm5', 'm6'};
first_experiment_count = 0;
last_experiment_count  = 34;
numfibers = 2;                                         % number of photometry inputs, keep at 2

% Variables saved to and loaded from procFile (data only)
dataVars = {'psthTime', 'mice', 'numfibers', 'numtotaltrials', ...
            'combinedPsthSuccessMatrix', 'combinedRTToneSuccessful', ...
            'combinedPsthWithoutSecondMatrix', 'combinedRTToneUnsuccessful', ...
            'combinedRTToneSuccessful_struct', 'combinedRTToneUnsuccessful_struct', ...
            'combinedPsthSuccess_struct', 'combinedPsthWithoutSecond_struct', ...
            'combinedITISuccessful_struct', 'combinedITIUnsuccessful_struct'};

%% -------------------- Load/Aggregate --------------------
% Outputs
%   psthTime                            1 x T time vector (s), t = 0 at initial cue onset
%   combinedPsthSuccessMatrix           successful trials x T x fibers, z-scored activity
%   combinedRTToneSuccessful            1 x successful trials, RT after the go cue (s)
%   combinedPsthWithoutSecondMatrix     unsuccessful trials x T x fibers, z-scored activity
%   combinedRTToneUnsuccessful          1 x unsuccessful trials, first-lick time after the initial cue (s)
%   combined*_struct                    the same data split by mouse (fields m1 ... m6)
%   numtotaltrials                      per-mouse, per-session trial counts (0 if the session is missing)
if ~reprocess && isfile(procFile)
    missingVars = setdiff(dataVars, who('-file', procFile));
    if ~isempty(missingVars)
        error('%s is missing %s. Set reprocess = true to rebuild it from the raw data.', ...
            procFile, strjoin(missingVars, ', '));
    end
    load(procFile, dataVars{:});
    fprintf('Loaded processed data from %s\n', procFile);
else
    combinedRTToneSuccessful_struct   = struct();
    combinedRTToneUnsuccessful_struct = struct();
    combinedPsthSuccess_struct        = struct();
    combinedPsthWithoutSecond_struct  = struct();
    combinedITISuccessful_struct      = struct();
    combinedITIUnsuccessful_struct    = struct();
    numtotaltrials                    = struct();
    psthTimeRef = [];
    for protocolIdx = 1:length(protocols)
        protocolPath = fullfile(basePath, protocols{protocolIdx});
        for mouseIdx = 1:length(mice)
            mouseName = mice{mouseIdx};
            mousePath = fullfile(protocolPath, mouseName);
            addpath(mousePath);
            experiments = arrayfun(@(n) sprintf('experiment_%03d', n), first_experiment_count:last_experiment_count, ...
                'UniformOutput', false);
            combinedRTToneSuccessful_struct.(mouseName)   = [];
            combinedRTToneUnsuccessful_struct.(mouseName) = [];
            combinedPsthSuccess_struct.(mouseName)        = [];
            combinedPsthWithoutSecond_struct.(mouseName)  = [];
            combinedITISuccessful_struct.(mouseName)      = [];
            combinedITIUnsuccessful_struct.(mouseName)    = [];
            for experimentIdx = 1:length(experiments)
                experimentPath = fullfile(mousePath, experiments{experimentIdx});
                [~, ITISuccessful, ITIUnsuccessful, RTToneSuccessful, RTToneUnsuccessful, RTSuccessful, ~, psthSuccessMatrix, psthWithoutSecondMatrix, psthTime] = ...
                    processDataForExperiment_zscored(experimentPath);
                if isempty(psthTimeRef), psthTimeRef = psthTime; end                % same time base for every session
                combinedRTToneSuccessful_struct.(mouseName)   = [combinedRTToneSuccessful_struct.(mouseName), RTToneSuccessful];
                combinedRTToneUnsuccessful_struct.(mouseName) = [combinedRTToneUnsuccessful_struct.(mouseName), RTToneUnsuccessful];
                combinedPsthSuccess_struct.(mouseName)        = [combinedPsthSuccess_struct.(mouseName); psthSuccessMatrix];
                combinedPsthWithoutSecond_struct.(mouseName)  = [combinedPsthWithoutSecond_struct.(mouseName); psthWithoutSecondMatrix];
                combinedITISuccessful_struct.(mouseName)      = [combinedITISuccessful_struct.(mouseName), ITISuccessful];
                combinedITIUnsuccessful_struct.(mouseName)    = [combinedITIUnsuccessful_struct.(mouseName), ITIUnsuccessful];
                numtotaltrials.(mouseName).(experiments{experimentIdx}) = length(RTSuccessful);
            end
        end
    end
    % Concatenate across mice, in the order listed in mice
    combinedRTToneSuccessful        = [];
    combinedRTToneUnsuccessful      = [];
    combinedPsthSuccessMatrix       = [];
    combinedPsthWithoutSecondMatrix = [];
    for mouseIdx = 1:length(mice)
        mouseName = mice{mouseIdx};
        combinedRTToneSuccessful        = [combinedRTToneSuccessful,   combinedRTToneSuccessful_struct.(mouseName)];
        combinedRTToneUnsuccessful      = [combinedRTToneUnsuccessful, combinedRTToneUnsuccessful_struct.(mouseName)];
        combinedPsthSuccessMatrix       = cat(1, combinedPsthSuccessMatrix,       combinedPsthSuccess_struct.(mouseName));
        combinedPsthWithoutSecondMatrix = cat(1, combinedPsthWithoutSecondMatrix, combinedPsthWithoutSecond_struct.(mouseName));
    end
    psthTime = psthTimeRef;
    close all;                          % diagnostic plots drawn by processDataForExperiment_zscored
    save(procFile, dataVars{:});
    fprintf('Saved processed data to %s\n', procFile);
end

%% =====================================================================================
%% Shared definitions (used by all figure sections)
%% =====================================================================================
set(groot, 'defaultFigureWindowStyle', 'normal');      % also set here for runs that start from this section
fiberMD   = 1;                          % fiber 1 = MD axons in dmPFC (MD->dmPFC); fiber 2 = MD cell bodies
fastRT    = [0 0.02];                   % fast successful trials: 0 <= RT < 20 ms
slowRT    = [0.02 0.5];                 % slow successful trials: 20 <= RT <= 500 ms
yLimTrace = [-0.75 1.75];               % minimum y-range for trace panels

winIntr = (psthTime >= -4) & (psthTime <  0);   % intrinsic preparatory period
winExtr = (psthTime >=  0) & (psthTime <= 2);   % extrinsic preparatory period
winIE   = {winIntr, winExtr};

RT  = combinedRTToneSuccessful(:);              % successful-trial RTs (s)
PS  = combinedPsthSuccessMatrix;                % successful trials x time x fibers
assert(numel(RT) == size(PS,1), 'Successful RTs and activity matrix have different numbers of trials.');
nTr = numel(RT);
fastMask = RT >= fastRT(1) & RT <  fastRT(2);
slowMask = RT >= slowRT(1) & RT <= slowRT(2);

% Mouse identity of each pooled successful trial
nPerMouse = cellfun(@(m) numel(combinedRTToneSuccessful_struct.(m)), mice);
assert(sum(nPerMouse) == nTr, 'Per-mouse trial counts do not match the pooled total.');
mouseID = repelem((1:numel(mice))', nPerMouse(:));

% Hedges' g (small-sample corrected) between all non-missing values of x and y
hg = @(x,y) (1 - 3/(4*(sum(~isnan(x(:)))+sum(~isnan(y(:))))-9)) * (mean(x(:),'omitnan') - mean(y(:),'omitnan')) / ...
     sqrt(((sum(~isnan(x(:)))-1)*var(x(:),'omitnan') + (sum(~isnan(y(:)))-1)*var(y(:),'omitnan')) / (sum(~isnan(x(:)))+sum(~isnan(y(:)))-2));
% Analytic 95% CI of g from its large-sample variance, with nX and nY observations
ciG = @(g, nX, nY) g + [-1 1] * 1.96 * sqrt((nX + nY) / (nX * nY) + g^2 / (2 * (nX + nY)));
% p-value label: decimal for p >= 0.001, otherwise a x 10^b
pick = @(c, i) c{i};
fmtP = @(p) pick({sprintf('p = %.2g', p), ...
                  sprintf('p = %.1f \\times 10^{%d}', p / 10^floor(log10(p)), floor(log10(p)))}, 1 + (p < 1e-3));

%% =====================================================================================
%% Figure 5: Thalamofrontal neural dynamics in mice (panels c-j)
%% =====================================================================================
%   c  Distribution of RTs for successful trials
%   d  Example single trials (fast and slow)
%   e  Trial-aligned activity for RT bins ordered from fastest to slowest
%   f  Extrinsic-period activity (0 to 2 s) versus RT, linear fit
%   g  Trial-aligned activity for cumulative subsets of the fastest trials
%   h  Intrinsic-period activity (-4 to 0 s) versus RT, quadratic fit (descriptive)
%   i  Trials with RT 0-20 ms versus 20-500 ms
%   j  Fastest versus slowest third of trials with RT <= 100 ms
%   Statistics for i and j: two-sample t-test and Hedges' g with analytic 95% CIs, for the
%   intrinsic and extrinsic periods. Stored in fig5Stats for Figure 6a.

%% -------------------- Settings --------------------
cfg.errMode  = 'samples';               % error bars in f and h:
                                        %   'samples' = s.e.m. over all trial x time-sample values
                                        %   'trials'  = s.e.m. over per-trial window means
cfg.minObs   = 100;                     % minimum trials per RT bin (panels e, f)
cfg.stepMs   = 20;                      % RT bin width and widening step, ms (panels e, f)
cfg.segments = [10 9 8 7 6 5 4 3 2];    % cumulative subsets: fastest 1/10 ... fastest 1/2 (panels g, h)
cfg.rt100    = 0.1;                     % RT <= 100 ms subset (panel j)

maxRTms = 1000 * slowRT(2);
[~, rtOrder] = sort(RT, 'ascend');      % trial indices from fastest to slowest
if strcmp(cfg.errMode, 'trials')
    semFn = @(X) std(mean(X, 2, 'omitnan'), 'omitnan') / sqrt(sum(~all(isnan(X), 2)));
else
    semFn = @(X) std(X(:), 'omitnan') / sqrt(sum(~isnan(X(:))));
end
nSess = cellfun(@(m) sum(structfun(@(v) v > 0, numtotaltrials.(m))), mice);   % sessions per mouse

%% -------------------- Panel c: RT distribution --------------------
figure('Name', 'Fig 5c - RT distribution');
histogram(RT, 'BinWidth', 0.01, 'BinLimits', [0 slowRT(2)]);
xlabel('Reaction Time (s)'); ylabel('Count'); box off;
title(sprintf('Successful trials (n = %d)', nTr));
fprintf('[5c] n = %d successful trials, 10-ms bins\n', nTr);

%% -------------------- Panel d: example trials --------------------
% Second-fastest and second-slowest successful trials
iFast = rtOrder(2);  iSlow = rtOrder(end-1);
figure('Name', 'Fig 5d - Example trials');
plot(psthTime, PS(iFast,:,fiberMD), 'b', 'LineWidth', 1.5); hold on;
plot(psthTime, PS(iSlow,:,fiberMD), 'r', 'LineWidth', 1.5);
xline(0, 'k-'); xline(2, 'k--'); xline(2.5, 'k--');
xlabel('Time (s)'); ylabel('z-score'); xlim([-10 10]); box off; hold off;
legend({sprintf('Fast trial (RT = %.1f ms)', 1000*RT(iFast)), sprintf('Slow trial (RT = %.1f ms)', 1000*RT(iSlow))}, ...
    'Location', 'best', 'Box', 'off');
fprintf('[5d] fast RT = %.1f ms (%s); slow RT = %.1f ms (%s)\n', ...
    1000*RT(iFast), mice{mouseID(iFast)}, 1000*RT(iSlow), mice{mouseID(iSlow)});

%% -------------------- RT bins (panels e, f) --------------------
% Bins start 20 ms wide and are widened in 20-ms steps until each holds at least
% cfg.minObs trials. Trials remaining after the last complete bin are merged into it.
RTms    = 1000 * RT;
edgesMs = 0;  lo = 0;  hi = cfg.stepMs;
while hi <= maxRTms
    if sum(RTms >= lo & RTms < hi) >= cfg.minObs
        edgesMs(end+1) = hi; %#ok<SAGROW>
        lo = hi;  hi = lo + cfg.stepMs;
    else
        hi = hi + cfg.stepMs;
    end
end
if numel(edgesMs) == 1
    edgesMs = [0 maxRTms];
elseif lo < maxRTms
    edgesMs(end) = maxRTms;
end
nBins = numel(edgesMs) - 1;
binOf = zeros(nTr, 1);
for k = 1:nBins
    if k < nBins, in = RTms >= edgesMs(k) & RTms <  edgesMs(k+1);
    else,         in = RTms >= edgesMs(k) & RTms <= edgesMs(k+1); end
    binOf(in) = k;
end
binCounts = accumarray(binOf(binOf > 0), 1, [nBins 1]);
if any(binOf == 0), warning('%d trials fall outside the RT bins.', sum(binOf == 0)); end
fprintf('[5e/f] %d bins, %d of %d trials. Bin edges (ms): %s\n', nBins, sum(binCounts), nTr, mat2str(edgesMs));
fprintf('       trials per bin: %s\n', mat2str(binCounts'));

%% -------------------- Panel e: RT-binned trial-aligned activity --------------------
colorsE = jet(nBins);
figure('Name', 'Fig 5e - RT-binned activity');
for f = 1:numfibers
    subplot(numfibers, 1, f); hold on;
    yLo = yLimTrace(1);  yHi = yLimTrace(2);
    for k = 1:nBins
        X  = PS(binOf == k, :, f);
        mu = mean(X, 1, 'omitnan');
        se = std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));     % s.e.m. across trials
        fill([psthTime, fliplr(psthTime)], [mu + se, fliplr(mu - se)], colorsE(k,:), 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        plot(psthTime, mu, 'Color', colorsE(k,:), 'LineWidth', 1.5);
        yLo = min(yLo, min(mu - se));  yHi = max(yHi, max(mu + se));
    end
    xline(0, 'k-', 'LineWidth', 2); xline(2, 'k--', 'LineWidth', 2); xline(2.5, 'k--', 'LineWidth', 2);
    xlabel('Time (s)'); ylabel('z-score'); ylim([yLo yHi]);
    title(sprintf('Fiber %d: %d trials in %d RT bins', f, sum(binCounts), nBins));
    box off; hold off;
end

%% -------------------- Panel f: extrinsic activity vs RT --------------------
% Each point is one RT bin: x = mean RT of its trials, y = mean z-score over all
% trials and time samples in the extrinsic period. Unweighted least-squares linear
% fit to the bin means; two-sided t-test on the slope.
xF = nan(nBins,1);  yF = nan(nBins,1);  eF = nan(nBins,1);
for k = 1:nBins
    X     = PS(binOf == k, winExtr, fiberMD);
    xF(k) = mean(RT(binOf == k));
    yF(k) = mean(X(:), 'omitnan');
    eF(k) = semFn(X);
end
mdlF = fitlm(xF, yF);
ciF  = coefCI(mdlF);
pF   = mdlF.Coefficients.pValue(2);
r2F  = mdlF.Rsquared.Ordinary;
xqF  = linspace(min(xF), max(xF), 100)';
[yqF, yqFci] = predict(mdlF, xqF);              % pointwise 95% confidence band of the fit

figure('Name', 'Fig 5f - Extrinsic activity vs RT');
hold on;
for k = 1:nBins
    errorbar(xF(k), yF(k), eF(k), 'o', 'MarkerSize', 8, 'MarkerFaceColor', colorsE(k,:), 'Color', colorsE(k,:));
end
plot(xqF, yqF, '-r');
plot(xqF, yqFci(:,1), 'b--');  plot(xqF, yqFci(:,2), 'b--');
text(0.95, 0.95, sprintf('R^2 = %.2f\n%s', r2F, fmtP(pF)), 'Units', 'normalized', ...
    'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'FontSize', 12);
xlabel('Mean RT (s)'); ylabel('Mean z-score (0 to 2 s)');
box off; hold off;
fprintf(['[5f] n = %d bins (%d trials); slope = %.3f z/s (95%% CI %.3f to %.3f); ', ...
         't(%d) = %.2f; two-sided p = %.3g; R^2 = %.2f; error bars: s.e.m. over %s\n'], ...
    nBins, sum(binCounts), mdlF.Coefficients.Estimate(2), ciF(2,1), ciF(2,2), mdlF.DFE, ...
    mdlF.Coefficients.tStat(2), pF, r2F, cfg.errMode);

%% -------------------- Panel g: fastest-trial subsets --------------------
% Cumulative subsets of the fastest successful trials, from the fastest 1/10 to the fastest 1/2.
nSeg    = numel(cfg.segments);
segN    = floor(nTr ./ cfg.segments);
segIdx  = arrayfun(@(nn) rtOrder(1:nn), segN, 'UniformOutput', false);
colorsG = jet(nSeg);
figure('Name', 'Fig 5g - Fastest-trial subsets');
for f = 1:numfibers
    subplot(numfibers, 1, f); hold on;
    yLo = yLimTrace(1);  yHi = yLimTrace(2);
    for s = 1:nSeg
        X  = PS(segIdx{s}, :, f);
        mu = mean(X, 1, 'omitnan');
        se = std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));
        fill([psthTime, fliplr(psthTime)], [mu + se, fliplr(mu - se)], colorsG(s,:), 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        plot(psthTime, mu, 'Color', colorsG(s,:), 'LineWidth', 1.5);
        yLo = min(yLo, min(mu - se));  yHi = max(yHi, max(mu + se));
    end
    xline(0, 'k-'); xline(2, 'k--'); xline(2.5, 'k--');
    xlabel('Time (s)'); ylabel('z-score'); ylim([yLo yHi]);
    title(sprintf('Fiber %d: fastest 1/10 to 1/2 of trials (largest subset n = %d)', f, segN(end)));
    box off; hold off;
end
fprintf('[5g/h] subset sizes, fastest 1/10 to 1/2: %s\n', mat2str(segN));

%% -------------------- Panel h: intrinsic activity vs RT --------------------
% Each point is one subset from panel g: x = mean RT, y = mean z-score over all
% trials and time samples in the intrinsic period. The subsets are cumulative (each
% contains all faster trials), so the points are not independent; the least-squares
% quadratic fit and its R^2 are shown descriptively.
trialMean = mean(PS(:, winIntr, fiberMD), 2, 'omitnan');     % per-trial intrinsic-period mean
xH = nan(nSeg,1);  eH = nan(nSeg,1);
for s = 1:nSeg
    xH(s) = mean(RT(segIdx{s}));
    eH(s) = semFn(PS(segIdx{s}, winIntr, fiberMD));
end
cs = cumsum(trialMean(rtOrder));
yH = cs(segN) ./ segN(:);                       % subset means, fastest 1/10 first
mdlH = fitlm(xH, yH, 'purequadratic');
r2H  = mdlH.Rsquared.Ordinary;
xqH  = linspace(min(xH), max(xH), 100)';
yqH  = predict(mdlH, xqH);                      % fitted quadratic curve

figure('Name', 'Fig 5h - Intrinsic activity vs RT');
hold on;
for s = 1:nSeg
    errorbar(xH(s), yH(s), eH(s), 'o', 'MarkerSize', 8, 'MarkerFaceColor', colorsG(s,:), 'Color', colorsG(s,:));
end
plot(xqH, yqH, '-r');
text(0.95, 0.95, sprintf('R^2 = %.2f', r2H), 'Units', 'normalized', ...
    'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'FontSize', 12);
xlabel('Mean RT (s)'); ylabel('Mean z-score (-4 to 0 s)');
box off; hold off;
fprintf('[5h] n = %d cumulative subsets; quadratic R^2 = %.2f (descriptive); error bars: s.e.m. over %s\n', ...
    nSeg, r2H, cfg.errMode);

%% -------------------- Panel i: RT 0-20 ms vs 20-500 ms --------------------
figure('Name', 'Fig 5i - RT 0-20 ms vs 20-500 ms');
for f = 1:numfibers
    subplot(numfibers, 1, f); hold on;
    yLo = yLimTrace(1);  yHi = yLimTrace(2);
    grpI = {fastMask, slowMask};  colI = {'b', 'r'};
    for g = 1:2
        X  = PS(grpI{g}, :, f);
        mu = mean(X, 1, 'omitnan');
        se = std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));
        fill([psthTime, fliplr(psthTime)], [mu + se, fliplr(mu - se)], colI{g}, 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        plot(psthTime, mu, colI{g});
        yLo = min(yLo, min(mu - se));  yHi = max(yHi, max(mu + se));
    end
    xline(0, 'k-'); xline(2, 'k--'); xline(2.5, 'k--');
    xlabel('Time (s)'); ylabel('z-score'); ylim([yLo yHi]);
    title(sprintf('Fiber %d: RT 0-20 ms (n = %d) vs 20-500 ms (n = %d)', f, sum(fastMask), sum(slowMask)));
    box off; hold off;
end
fprintf('[5i] RT 0-20 ms: n = %d trials; RT 20-500 ms: n = %d trials\n', sum(fastMask), sum(slowMask));

%% -------------------- Panel j: fastest vs slowest third, RT <= 100 ms --------------------
% Trials with RT <= 100 ms are ranked by RT and split by rank into thirds of
% k = floor(n/3) trials: the fastest third is ranks 1 to k and the slowest third is
% ranks n-k+1 to n.
in100    = RT <= cfg.rt100;
idx100   = find(in100);
[~, o]   = sort(RT(idx100), 'ascend');
n100     = numel(idx100);
kThird   = floor(n100 / 3);
iFastest = idx100(o(1:kThird));
iSlowest = idx100(o(n100 - kThird + 1:n100));
fastestMask = false(nTr, 1);  fastestMask(iFastest) = true;
slowestMask = false(nTr, 1);  slowestMask(iSlowest) = true;
rtRangeFast = 1000 * [min(RT(iFastest)) max(RT(iFastest))];   % ms
rtRangeSlow = 1000 * [min(RT(iSlowest)) max(RT(iSlowest))];   % ms

figure('Name', 'Fig 5j - Fastest vs slowest third (RT <= 100 ms)');
for f = 1:numfibers
    subplot(numfibers, 1, f); hold on;
    yLo = yLimTrace(1);  yHi = yLimTrace(2);
    grpJ = {fastestMask, slowestMask};  colJ = {'b', 'c'};
    for g = 1:2
        X  = PS(grpJ{g}, :, f);
        mu = mean(X, 1, 'omitnan');
        se = std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));
        fill([psthTime, fliplr(psthTime)], [mu + se, fliplr(mu - se)], colJ{g}, 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        plot(psthTime, mu, colJ{g});
        yLo = min(yLo, min(mu - se));  yHi = max(yHi, max(mu + se));
    end
    xline(0, 'k-'); xline(2, 'k--'); xline(2.5, 'k--');
    xlabel('Time (s)'); ylabel('z-score'); ylim([yLo yHi]);
    title(sprintf('Fiber %d: RT <= 100 ms, fastest third (n = %d) vs slowest third (n = %d)', f, kThird, kThird));
    box off; hold off;
end
fprintf('[5j] RT <= 100 ms: n = %d; fastest third n = %d (RT %.1f-%.1f ms); slowest third n = %d (RT %.1f-%.1f ms)\n', ...
    n100, kThird, rtRangeFast, kThird, rtRangeSlow);

%% -------------------- Trial counts per mouse --------------------
grpMasks = {true(nTr,1), fastMask, slowMask, in100, fastestMask, slowestMask};
grpNames = {'AllSuccessful', 'RT_0_20ms', 'RT_20_500ms', 'RT_le100ms', 'Fastest3rd', 'Slowest3rd'};
cnt = zeros(numel(mice), numel(grpMasks));
for g = 1:numel(grpMasks)
    cnt(:,g) = accumarray(mouseID(grpMasks{g}), 1, [numel(mice) 1]);
end
fprintf('\n===== Figure 5: trial counts per mouse =====\n');
disp(array2table([nSess(:) cnt], 'VariableNames', [{'Sessions'} grpNames], 'RowNames', mice(:)));
fprintf('Total: %d mice, %d sessions, %d successful trials\n\n', numel(mice), sum(nSess), nTr);

%% -------------------- Statistics for panels i and j (effect sizes plotted in Figure 6a) --------------------
% For each comparison and period, all trial x time-sample values of fiber 1 are pooled
% per group and compared with a two-sided two-sample t-test. Hedges' g (faster minus
% slower trials) is computed on the same values. The 95% CI of g is computed from its
% large-sample variance, with every trial x time-sample value as an observation.
% Results are stored in fig5Stats and used by Figure 6a.
cmpIJ = struct( ...
    'label',    {'5i', '5j'}, ...
    'fastMask', {fastMask, fastestMask}, ...
    'slowMask', {slowMask, slowestMask}, ...
    'contrast', {sprintf('Fast (%g-%g ms) vs Slow (%g-%g ms)', 1000*fastRT, 1000*slowRT), ...
                 sprintf('fastest third (%.1f-%.1f ms) vs slowest third (%.1f-%.1f ms)', rtRangeFast, rtRangeSlow)});
wLab = {'-4 to 0 s', '0 to 2 s'};
fig5Stats = cell(1, numel(cmpIJ));
for c = 1:numel(cmpIJ)
    iF = find(cmpIJ(c).fastMask);  iS = find(cmpIJ(c).slowMask);
    nF = numel(iF);                nS = numel(iS);
    gC = nan(1,2);  ciA = nan(2,2);  pv = nan(1,2);
    for w = 1:2
        ZF = PS(iF, winIE{w}, fiberMD);         % [trials x time samples]
        ZS = PS(iS, winIE{w}, fiberMD);
        gC(w)    = hg(ZF, ZS);
        ciA(w,:) = ciG(gC(w), sum(~isnan(ZF(:))), sum(~isnan(ZS(:))));
        [~, pv(w), ~, st] = ttest2(ZF(:), ZS(:));
        fprintf('[%s] %s: t(%d) = %.2f, two-sided p = %.3g | g = %.3f (analytic 95%% CI %.3f to %.3f) | n = %d vs %d trials\n', ...
            cmpIJ(c).label, wLab{w}, st.df, st.tstat, pv(w), gC(w), ciA(w,1), ciA(w,2), nF, nS);
    end
    fig5Stats{c} = struct('g', gC, 'ciAnalytic', ciA, 'pv', pv, 'nTr', [nF nS], 'contrast', cmpIJ(c).contrast);
end

%% =====================================================================================
%% Figure 6: Effect sizes and single-trial relationships between intrinsic MD->dmPFC activity and RT (panels a-f)
%% =====================================================================================
%   a  Hedges' g (faster minus slower trials) for the Figure 5i and 5j comparisons in the
%      intrinsic and extrinsic periods, with 95% CIs and two-sample t-test p-values (fig5Stats)
%   b  Hedges' g (fast minus slow) in the intrinsic and extrinsic periods across RT thresholds
%      (statistics as in Supplementary Figure 9)
%   c  Intrinsic-period Hedges' g (fast minus slow) for MD->dmPFC termini and MD cell bodies
%      across 10-ms fast RT windows (statistics as in Supplementary Figure 10)
%   d  Cumulative distributions of per-trial late intrinsic activity (-2 to 0 s) for fast
%      and slow trials; two-sample Kolmogorov-Smirnov test
%   e  Probability of a fast response in each quintile of per-trial late intrinsic activity;
%      Fisher's exact test, highest quintile versus the other four
%   f  Logistic regression of fast versus slow response on per-trial late intrinsic activity

%% -------------------- Settings --------------------
cfg6.lateWin     = [-2 0];              % late intrinsic period (s), [start, end)
cfg6.nQuant      = 5;                   % activity quantiles (panel e)
cfg6.showQuantCI = false;               % true: add 95% Clopper-Pearson CIs to panel e
cfg6.nBinsLogit  = 15;                  % equal-width activity bins for empirical probabilities (panel f)
cfg6.minBinN     = 10;                  % bins with fewer trials are not shown (panel f)
cfg6.xLimG       = 0.2;                 % panel a x-axis = [-xLimG, xLimG]
cfg6.autoWidenX  = false;               % true: widen the panel a x-axis if any CI falls outside it
cfg6.thresholds  = [0.01 0.02 0.03 0.04 0.05 0.075 0.1];   % fast/slow RT boundary (s), panel b
cfg6.fastStarts  = 0:0.005:0.04;        % start of each fast RT window (s), panel c
cfg6.fastWidth   = 0.01;                % width of the fast RT window (s), panel c
cfg6.alpha       = 0.05;                % family-wise alpha for the Bonferroni correction (panels b, c)
cfg6.showCI      = true;                % true: add 95% CIs of g to panels b and c
cfg6.yLimB       = [-0.1 0.275];        % panel b y-axis
cfg6.yLimC       = [-0.275 0.275];      % panel c y-axis

winLate = (psthTime >= cfg6.lateWin(1)) & (psthTime < cfg6.lateWin(2));
lateZ   = mean(PS(:, winLate, fiberMD), 2, 'omitnan');           % one value per trial
isFast  = fastMask & ~isnan(lateZ);
isSlow  = slowMask & ~isnan(lateZ);
fprintf('[6] late intrinsic window %g to %g s (%d samples); fast n = %d, slow n = %d trials\n', ...
    cfg6.lateWin, sum(winLate), sum(isFast), sum(isSlow));

%% -------------------- Panel a: Hedges' g for Figure 5i and 5j --------------------
% Black: Figure 5i (RT 0-20 ms vs 20-500 ms). Blue: Figure 5j (fastest vs slowest third of
% trials with RT <= 100 ms). Squares, Hedges' g; lines, 95% CI; text, t-test p.
assert(exist('fig5Stats', 'var') == 1, 'fig5Stats not found. Run the Figure 5 section first.');
CIa    = {fig5Stats{1}.ciAnalytic, fig5Stats{2}.ciAnalytic};
colA   = {[0 0 0], [0 0.3 0.9]};
lgdA   = {'All trials (RT \leq 500 ms)', 'Fastest trials (RT \leq 100 ms)'};
rowLab = {'Intrinsic period (-4 to 0 s)', 'Extrinsic period (0 to 2 s)'};
yGap   = 0.14;
allCI  = [CIa{1}(:); CIa{2}(:)];
L = cfg6.xLimG;
if any(abs(allCI) > L)
    if cfg6.autoWidenX
        L = 1.1 * max(abs(allCI));
    else
        warning('%d CI bounds fall outside [-%.2f, %.2f] and are clipped (largest |bound| = %.3f).', ...
            sum(abs(allCI) > L), L, L, max(abs(allCI)));
    end
end
xl = [-L L];

figure('Name', 'Fig 6a - Hedges g, Figure 5i and 5j', 'Position', [100 100 900 420]);
hold on;
xline(0, 'k-', 'LineWidth', 1);
hA = gobjects(1,2);
for w = 1:2
    for k = 1:2
        yy = w + (2*k - 3) * yGap;              % Figure 5i above, Figure 5j below each tick
        plot(CIa{k}(w,:), [yy yy], '-', 'Color', colA{k}, 'LineWidth', 2);
        hA(k) = plot(fig5Stats{k}.g(w), yy, 's', 'MarkerSize', 9, 'MarkerFaceColor', colA{k}, 'MarkerEdgeColor', colA{k});
        text(xl(2) + 0.02*diff(xl), yy, fmtP(fig5Stats{k}.pv(w)), 'HorizontalAlignment', 'left', 'Clipping', 'off', 'Color', colA{k});
    end
end
xlim(xl);  ylim([0.5 2.5]);
set(gca, 'YDir', 'reverse', 'YTick', [1 2], 'YTickLabel', rowLab, 'XTick', round(linspace(-L, L, 5), 3));
xlabel('Effect size (Hedges'' g) between faster and slower trials');
legend(hA, lgdA, 'Location', 'northwest', 'Box', 'off');
set(gca, 'Position', [0.25 0.17 0.55 0.72]);
box off; hold off;

%% -------------------- Panel b: Hedges' g across RT thresholds --------------------
% Successful trials are split at each RT threshold into fast (0 <= RT < threshold) and slow
% (threshold <= RT <= 500 ms) trials, as in Supplementary Figure 9. Hedges' g (fast minus
% slow) and the two-sample t-test use all trial x time-sample values in each period.
% Filled markers, significant after Bonferroni correction across all thresholds and both
% periods; open markers, not significant.
nThr6 = numel(cfg6.thresholds);
g6b = nan(nThr6,2);  p6b = nan(nThr6,2);  t6b = nan(nThr6,2);  df6b = nan(nThr6,2);  ci6b = nan(nThr6,2,2);  n6b = zeros(nThr6,2);
for k = 1:nThr6
    fk = RT >= 0 & RT < cfg6.thresholds(k);
    sk = RT >= cfg6.thresholds(k) & RT <= slowRT(2);
    n6b(k,:) = [sum(fk) sum(sk)];
    for w = 1:2
        ZF = PS(fk, winIE{w}, fiberMD);  ZS = PS(sk, winIE{w}, fiberMD);
        g6b(k,w) = hg(ZF, ZS);
        [~, p6b(k,w), ~, st] = ttest2(ZF(:), ZS(:));     % two-sided two-sample t-test
        t6b(k,w) = st.tstat;  df6b(k,w) = st.df;
        ci6b(k,w,:) = ciG(g6b(k,w), sum(~isnan(ZF(:))), sum(~isnan(ZS(:))));
    end
end
alpha6b = cfg6.alpha / numel(p6b);                       % Bonferroni: thresholds x periods
sig6b   = p6b < alpha6b;

col6b = {[0.85 0.15 0.55], [0.93 0.60 0.20]};            % intrinsic, extrinsic
lgd6b = {'Intrinsic period (-4 to 0 s)', 'Extrinsic period (0 to 2 s)'};
xB = 1:nThr6;
figure('Name', 'Fig 6b - Hedges g across RT thresholds', 'Position', [100 100 560 560]);
hold on;
yline(0, 'k-', 'LineWidth', 1);
hB = gobjects(1,3);
for w = [2 1]                                            % intrinsic drawn on top
    if cfg6.showCI
        for k = 1:nThr6, plot([xB(k) xB(k)], squeeze(ci6b(k,w,:)), '-', 'Color', col6b{w}, 'LineWidth', 1); end
    end
    plot(xB, g6b(:,w), '-', 'Color', col6b{w}, 'LineWidth', 2);
    plot(xB(~sig6b(:,w)), g6b(~sig6b(:,w),w), 'o', 'MarkerSize', 9, 'LineWidth', 2, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', col6b{w});
    plot(xB( sig6b(:,w)), g6b( sig6b(:,w),w), 'o', 'MarkerSize', 9, 'LineWidth', 2, 'MarkerFaceColor', col6b{w}, 'MarkerEdgeColor', col6b{w});
    hB(w) = plot(nan, nan, '-o', 'Color', col6b{w}, 'LineWidth', 2, 'MarkerSize', 9, 'MarkerFaceColor', col6b{w}, 'MarkerEdgeColor', col6b{w});
end
hB(3) = plot(nan, nan, 'o', 'MarkerSize', 9, 'LineWidth', 2, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', [0.4 0.4 0.4]);
xlim([0.5 nThr6 + 0.5]);  ylim(cfg6.yLimB);
text(nThr6 + 0.4, 0, 'higher in fast trials', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'Color', [0.4 0.4 0.4]);
text(0.6,         0, 'higher in slow trials', 'HorizontalAlignment', 'left',  'VerticalAlignment', 'top',    'Color', [0.4 0.4 0.4]);
set(gca, 'XTick', xB, 'XTickLabel', arrayfun(@(t) sprintf('%g', 1000*t), cfg6.thresholds, 'UniformOutput', false));
xlabel('RT threshold separating fast from slow trials (ms)');
ylabel('Effect size (Hedges'' g), fast minus slow trials');
legend(hB, [lgd6b, {'n.s. after Bonferroni correction'}], 'Location', 'northeast', 'Box', 'off');
axis square; box off; hold off;

%% -------------------- Panel c: intrinsic Hedges' g in MD->dmPFC termini and MD cell bodies --------------------
% Fast trials are successful trials with RT in overlapping 10-ms windows; slow trials are
% successful trials with RT from the median RT to 500 ms, as in Supplementary Figure 10.
% The panel shows Hedges' g (fast minus slow) in the intrinsic period for both fibers.
% Filled markers, significant after Bonferroni correction across all windows, both periods
% and both fibers; open markers, not significant.
slow6c  = RT >= median(RT, 'omitnan') & RT <= slowRT(2);
nWin6   = numel(cfg6.fastStarts);
g6c = nan(nWin6,2,2);  p6c = nan(nWin6,2,2);  t6c = nan(nWin6,2,2);  df6c = nan(nWin6,2,2);  ci6c = nan(nWin6,2,2,2);   % window, period, fiber
n6c = zeros(nWin6,1);
for k = 1:nWin6
    fk = RT >= cfg6.fastStarts(k) & RT < cfg6.fastStarts(k) + cfg6.fastWidth;
    n6c(k) = sum(fk);
    for w = 1:2
        for f = 1:2
            ZF = PS(fk, winIE{w}, f);  ZS = PS(slow6c, winIE{w}, f);
            g6c(k,w,f) = hg(ZF, ZS);
            [~, p6c(k,w,f), ~, st] = ttest2(ZF(:), ZS(:));   % two-sided two-sample t-test
            t6c(k,w,f) = st.tstat;  df6c(k,w,f) = st.df;
            ci6c(k,w,f,:) = ciG(g6c(k,w,f), sum(~isnan(ZF(:))), sum(~isnan(ZS(:))));
        end
    end
end
alpha6c = cfg6.alpha / numel(p6c);                       % Bonferroni: windows x periods x fibers
sig6c   = p6c < alpha6c;

col6c = {[0 0 0], [0.85 0.1 0.1]};                       % MD->dmPFC termini, MD cell bodies
lgd6c = {'MD\rightarrowdmPFC termini', 'MD cell bodies'};
xC = 1:nWin6;  wC = 1;                                   % intrinsic period
figure('Name', 'Fig 6c - Intrinsic Hedges g, MD->dmPFC termini vs MD cell bodies', 'Position', [100 100 560 560]);
hold on;
yline(0, 'k-', 'LineWidth', 1);
hC = gobjects(1,3);
for f = [2 1]                                            % termini drawn on top
    gf = g6c(:,wC,f);  sf = sig6c(:,wC,f);
    if cfg6.showCI
        for k = 1:nWin6, plot([xC(k) xC(k)], squeeze(ci6c(k,wC,f,:)), '-', 'Color', col6c{f}, 'LineWidth', 1); end
    end
    plot(xC, gf, '-', 'Color', col6c{f}, 'LineWidth', 2);
    plot(xC(~sf), gf(~sf), 'o', 'MarkerSize', 9, 'LineWidth', 2, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', col6c{f});
    plot(xC( sf), gf( sf), 'o', 'MarkerSize', 9, 'LineWidth', 2, 'MarkerFaceColor', col6c{f}, 'MarkerEdgeColor', col6c{f});
    hC(f) = plot(nan, nan, '-o', 'Color', col6c{f}, 'LineWidth', 2, 'MarkerSize', 9, 'MarkerFaceColor', col6c{f}, 'MarkerEdgeColor', col6c{f});
end
hC(3) = plot(nan, nan, 'o', 'MarkerSize', 9, 'LineWidth', 2, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', [0.4 0.4 0.4]);
xlim([0.5 nWin6 + 0.5]);  ylim(cfg6.yLimC);
text(nWin6 + 0.4, 0, 'higher in fast trials', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'Color', [0.4 0.4 0.4]);
text(0.6,         0, 'higher in slow trials', 'HorizontalAlignment', 'left',  'VerticalAlignment', 'top',    'Color', [0.4 0.4 0.4]);
set(gca, 'XTick', xC, 'XTickLabelRotation', 45, 'XTickLabel', ...
    arrayfun(@(s) sprintf('%g-%g', 1000*s, 1000*(s + cfg6.fastWidth)), cfg6.fastStarts, 'UniformOutput', false));
xlabel('RT window of the fast trials (ms)');
ylabel('Intrinsic-period effect size (Hedges'' g), fast minus slow trials');
legend(hC, [lgd6c, {'n.s. after Bonferroni correction'}], 'Location', 'northeast', 'Box', 'off');
axis square; box off; hold off;

%% -------------------- Panel d: cumulative distributions, fast vs slow --------------------
zF = lateZ(isFast);  zS = lateZ(isSlow);
[Ff, xf] = ecdf(zF);
[Fs, xs] = ecdf(zS);
[~, pKS, dKS] = kstest2(zF, zS);                % two-sided two-sample Kolmogorov-Smirnov test

figure('Name', 'Fig 6d - Cumulative distributions of late intrinsic activity');
stairs(xf, Ff, 'b-', 'LineWidth', 1.5); hold on;
stairs(xs, Fs, 'r-', 'LineWidth', 1.5);
text(0.05, 0.9, sprintf('KS D = %.3f\n%s', dKS, fmtP(pKS)), 'Units', 'normalized', 'VerticalAlignment', 'top');
xlabel('Late intrinsic period (-2 to 0 s) activity mean z-score');
ylabel('Cumulative probability');
legend({sprintf('Fast RTs (0-20 ms, n = %d)', numel(zF)), sprintf('Slow RTs (20-500 ms, n = %d)', numel(zS))}, ...
    'Location', 'southeast');
box off; hold off;

%% -------------------- Panel e: probability of a fast response by activity quintile --------------------
% All successful trials are ranked by late intrinsic activity and split into quintiles.
% Fisher's exact test compares the proportion of fast trials in the highest quintile with
% the other four quintiles combined.
inQ     = find(isFast | isSlow);
[~, oQ] = sort(lateZ(inQ), 'ascend');
edgesQ  = round(linspace(0, numel(inQ), cfg6.nQuant + 1));
nTotQ = zeros(1, cfg6.nQuant);  nFastQ = zeros(1, cfg6.nQuant);
for q = 1:cfg6.nQuant
    tq = inQ(oQ(edgesQ(q)+1 : edgesQ(q+1)));
    nTotQ(q)  = numel(tq);
    nFastQ(q) = sum(isFast(tq));
end
pFastQ = nFastQ ./ nTotQ;
tblQ = [nFastQ(end), nTotQ(end) - nFastQ(end); ...
        sum(nFastQ(1:end-1)), sum(nTotQ(1:end-1)) - sum(nFastQ(1:end-1))];    % rows: top quintile, others
[~, pFisher, stFisher] = fishertest(tblQ);      % two-sided

figure('Name', 'Fig 6e - Fast-response probability by activity quintile');
hold on;
if cfg6.showQuantCI
    [~, ciQ] = binofit(nFastQ, nTotQ);
    for q = 1:cfg6.nQuant, plot([q q], ciQ(q,:), 'k-', 'LineWidth', 1.5); end
end
plot(1:cfg6.nQuant, pFastQ, 'k-', 'LineWidth', 1.5);
plot(1:cfg6.nQuant, pFastQ, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 9);
text(0.4, 0.9, fmtP(pFisher), 'Units', 'normalized');
set(gca, 'XTick', 1:cfg6.nQuant, 'XTickLabel', arrayfun(@(q) sprintf('Q%d', q), 1:cfg6.nQuant, 'UniformOutput', false));
xlim([0.5 cfg6.nQuant + 0.5]);  ylim([0 1.25 * max(pFastQ)]);
xlabel({'Late intrinsic period (-2 to 0 s) activity mean z-score quantile', '(Q1 = lowest z-score, Q5 = highest z-score)'});
ylabel('P(RT < 20 ms)');
box off; hold off;
fprintf('[6e] trials per quintile: %s; fast trials per quintile: %s; P(fast): %s\n', ...
    mat2str(nTotQ), mat2str(nFastQ), mat2str(round(pFastQ, 4)));

%% -------------------- Panel f: logistic regression, fast vs slow --------------------
% logit P(fast) = b0 + b1 * activity, fitted across trials. Shading is the 95% confidence
% band of the fitted probability; points are observed proportions of fast trials in
% equal-width activity bins.
useD = isFast | isSlow;
xD = lateZ(useD);  yD = double(isFast(useD));
[bD, ~, stD] = glmfit(xD, yD, 'binomial', 'link', 'logit');
orCI = exp(bD(2) + [-1 1] * 1.96 * stD.se(2));

zGrid = linspace(min(xD), max(xD), 200)';
Xg    = [ones(size(zGrid)) zGrid];
eta   = Xg * bD;
seEta = sqrt(sum((Xg * stD.covb) .* Xg, 2));
edgesD = linspace(min(xD), max(xD), cfg6.nBinsLogit + 1);
binD   = discretize(xD, edgesD);
nBinD  = accumarray(binD, 1, [cfg6.nBinsLogit 1]);
pBinD  = accumarray(binD, yD, [cfg6.nBinsLogit 1]) ./ nBinD;
ctrD   = (edgesD(1:end-1) + edgesD(2:end))' / 2;
keepD  = nBinD >= cfg6.minBinN;

figure('Name', 'Fig 6f - Logistic regression, fast vs slow');
hold on;
fill([zGrid; flipud(zGrid)], 1 ./ (1 + exp(-[eta - 1.96*seEta; flipud(eta + 1.96*seEta)])), [0.85 0.85 0.85], 'EdgeColor', 'none');
plot(zGrid, 1 ./ (1 + exp(-eta)), 'k-', 'LineWidth', 1.5);
plot(ctrD(keepD), pBinD(keepD), 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 6);
text(0.4, 0.9, fmtP(stD.p(2)), 'Units', 'normalized');
xlabel('Late intrinsic period (-2 to 0 s) activity mean z-score');
ylabel('P(RT < 20 ms)');
box off; hold off;
fprintf('[6f] bins shown: %d of %d (bins with >= %d trials)\n', sum(keepD), cfg6.nBinsLogit, cfg6.minBinN);

%% -------------------- Values for the figure legend --------------------
fprintf('\n===== Figure 6 legend values =====\n');
for k = 1:2
    S = fig5Stats{k};
    fprintf('(a) %s [analytic CIs]: intrinsic g = %.3f (95%% CI %.3f to %.3f), p = %.2g; extrinsic g = %.3f (95%% CI %.3f to %.3f), p = %.2g; n = %d vs %d trials\n', ...
        S.contrast, S.g(1), CIa{k}(1,1), CIa{k}(1,2), S.pv(1), S.g(2), CIa{k}(2,1), CIa{k}(2,2), S.pv(2), S.nTr(1), S.nTr(2));
end
fprintf('(b) Bonferroni threshold p < %.2g (%d comparisons)\n', alpha6b, numel(p6b));
for k = 1:nThr6
    fprintf('    RT 0-%g ms (n = %d) vs %g-%g ms (n = %d) | intrinsic: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g | extrinsic: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g\n', ...
        1000*cfg6.thresholds(k), n6b(k,1), 1000*cfg6.thresholds(k), 1000*slowRT(2), n6b(k,2), ...
        g6b(k,1), ci6b(k,1,1), ci6b(k,1,2), df6b(k,1), t6b(k,1), p6b(k,1), ...
        g6b(k,2), ci6b(k,2,1), ci6b(k,2,2), df6b(k,2), t6b(k,2), p6b(k,2));
end
fprintf('(c) slow trials: RT %.1f-%.0f ms (n = %d); Bonferroni threshold p < %.2g (%d comparisons)\n', ...
    1000*median(RT, 'omitnan'), 1000*slowRT(2), sum(slow6c), alpha6c, numel(p6c));
for k = 1:nWin6
    fprintf('    fast RT %g-%g ms (n = %d) | intrinsic, MD->dmPFC termini: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g | intrinsic, MD cell bodies: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g\n', ...
        1000*cfg6.fastStarts(k), 1000*(cfg6.fastStarts(k) + cfg6.fastWidth), n6c(k), ...
        g6c(k,1,1), ci6c(k,1,1,1), ci6c(k,1,1,2), df6c(k,1,1), t6c(k,1,1), p6c(k,1,1), ...
        g6c(k,1,2), ci6c(k,1,2,1), ci6c(k,1,2,2), df6c(k,1,2), t6c(k,1,2), p6c(k,1,2));
end
fprintf('(d) n = %d fast, %d slow trials; D = %.3f, p = %.2g\n', numel(zF), numel(zS), dKS, pKS);
fprintf('(e) n = %d trials, %d-%d per quintile; odds ratio = %.2f (95%% CI %.2f to %.2f), p = %.2g\n', ...
    sum(nTotQ), min(nTotQ), max(nTotQ), stFisher.OddsRatio, stFisher.ConfidenceInterval, pFisher);
fprintf('(f) n = %d trials (%d fast); slope = %.2f log-odds per unit z-score (odds ratio %.2f, 95%% CI %.2f to %.2f); Wald z = %.2f, p = %.2g\n\n', ...
    numel(yD), sum(yD), bD(2), exp(bD(2)), orCI, stD.t(2), stD.p(2));


%% =====================================================================================
%% Supplementary Figure 8b-d: intrinsic preparatory versus resting ITI activity in mice
%% =====================================================================================
% Compares MD->dmPFC activity in the intrinsic preparatory window (-4 to 0 s before the
% initial cue) with activity in a resting window of the same inter-trial interval (ITI),
% after the previous trial's response has decayed.
%   Resting window   from 9 s after the start of the ITI, or from 10 s before the initial
%                    cue if that is later, to 1 s before the preparatory window (-5 s);
%                    at least 1 s long (ITI >= 15 s). Trials without such a window are
%                    excluded. The ITI starts at least 5.5 s after the previous trial's
%                    initial cue (2.5 s of cues, the time to the first lick and the 3-s
%                    drinking period), so the window starts at least 14.5 s after that cue,
%                    after its response has returned to baseline (9.5 s after cue onset).
%   Both windows are lick-free: successful trials and premature licks have no licks within
%   10 s before the initial cue.
%   Mean activity in each window is z-scored within mouse, and both are entered as
%   simultaneous predictors in mixed-effects regressions with a random intercept per mouse
%   (logistic, fitted by Laplace approximation, for binary outcomes; linear, fitted by
%   maximum likelihood, for RT percentile). The preparatory and resting coefficients are
%   compared with a Wald test.
% Panels
%   b  Trial-aligned activity for trials in the analysis cohort; within each trial, samples
%      before the start of the resting window are excluded
%   c  Fraction of trials contributing at each time point
%   d  Coefficients (log-odds per s.d., 95% CI) for resting and preparatory activity
% Also printed: all outcomes for the main and two alternative resting windows, and a check
% of the preparatory effect alone in all successful trials and in successful trials with
% ITIs of at least 13 s.
% Uses the per-mouse structs from the data processing section, including the ITI structs.

%% -------------------- Settings --------------------
cfgS8.c2cOffset     = 0.5;                  % added to the ITI; resting window starts decayClear - c2cOffset = 9 s after ITI onset
cfgS8.decayClear    = 9.5;                  % s after initial cue onset when the trial-averaged response returns to baseline
cfgS8.prepWin       = [-4 0];               % intrinsic preparatory window (s)
cfgS8.restGap       = 1;                    % resting window ends this many s before the preparatory window
cfgS8.restMinLen    = 1;                    % minimum resting-window length (s)
cfgS8.restFixed     = [-10 -8];             % alternative resting window 1: fixed, relative to the current cue (s)
cfgS8.restAnch      = [10 12];              % alternative resting window 2: with c2cOffset, 9.5 to 11.5 s after ITI onset
cfgS8.goCue         = 2;                    % go cue onset (s); premature licks occur before it
cfgS8.minPerMouse   = 10;                   % mice with fewer trials are excluded from within-mouse z-scoring
cfgS8.showPremature = false;                 % include premature-lick trials in panel b and the success vs
                                            % premature-lick model in panel d
col8 = {[0 0.447 0.741], [0.85 0.325 0.098], [0.5 0.5 0.5]};   % optimal, slower success, premature lick

%% -------------------- Trial arrays (successful and premature-lick trials, fiber 1) --------------------
X8 = [];  isS8 = [];  rt8 = [];  iti8 = [];  m8 = [];
for k = 1:numel(mice)
    mk = mice{k};
    ps = combinedPsthSuccess_struct.(mk);        rs = combinedRTToneSuccessful_struct.(mk);    is = combinedITISuccessful_struct.(mk);
    pf = combinedPsthWithoutSecond_struct.(mk);  ru = combinedRTToneUnsuccessful_struct.(mk);  iu = combinedITIUnsuccessful_struct.(mk);
    n  = min([size(ps,1), numel(rs), numel(is)]);
    nu = min([size(pf,1), numel(ru), numel(iu)]);
    if n > 0
        X8 = [X8; ps(1:n,:,fiberMD)];  isS8 = [isS8; true(n,1)];   rt8 = [rt8; rs(1:n)'];   iti8 = [iti8; is(1:n)'];   m8 = [m8; k*ones(n,1)];   %#ok<AGROW>
    end
    if nu > 0
        X8 = [X8; pf(1:nu,:,fiberMD)]; isS8 = [isS8; false(nu,1)]; rt8 = [rt8; ru(1:nu)'];  iti8 = [iti8; iu(1:nu)'];  m8 = [m8; k*ones(nu,1)];  %#ok<AGROW>
    end
end
% rt8: RT after the go cue for successful trials; first-lick time after the initial cue for premature licks
X8 = double(X8);  isS8 = logical(isS8);
keep8 = (isS8 & rt8 >= 0 & rt8 <= slowRT(2)) | (~isS8 & rt8 >= 0 & rt8 < cfgS8.goCue);
keep8 = keep8 & ~isnan(iti8) & ~all(isnan(X8), 2);
X8 = X8(keep8,:);  isS8 = isS8(keep8);  rt8 = rt8(keep8);  iti8 = iti8(keep8);  m8 = m8(keep8);
N8   = numel(isS8);
optm = isS8 & rt8 < fastRT(2);                         % optimal: successful trials with RT < 20 ms
[~, ~, gM] = unique(m8);  G = max(gM);

%% -------------------- Windows and within-mouse z-scoring --------------------
c2c        = iti8 + cfgS8.c2cOffset;
validStart = max(psthTime(1), -c2c + cfgS8.decayClear);   % resting-window start: 9 s after ITI onset, or -10 s if later
restEnd    = cfgS8.prepWin(1) - cfgS8.restGap;

atMouse = @(v) v(gM);                                     % per-mouse values expanded to trials
okMask  = @(m) m & atMouse(accumarray(gM(m), 1, [G 1]) >= cfgS8.minPerMouse);
zIn     = @(x, m) (x - atMouse(accumarray(gM(m), x(m), [G 1], @mean, NaN))) ./ atMouse(accumarray(gM(m), x(m), [G 1], @std, NaN));
nanOff  = @(m) double(m) ./ double(m);                    % 1 inside the mask, NaN outside
zWithin = @(x, m) zIn(x, okMask(m & isfinite(x))) .* nanOff(okMask(m & isfinite(x)));

winMean8 = @(a, b) mean(X8(:, psthTime >= a - 1e-9 & psthTime < b - 1e-9), 2, 'omitnan');
prepAct  = winMean8(cfgS8.prepWin(1), cfgS8.prepWin(2));
restFlex = NaN(N8,1);  okFlex = false(N8,1);
restAnch = NaN(N8,1);  okAnch = false(N8,1);
for r = 1:N8
    if restEnd - validStart(r) >= cfgS8.restMinLen
        restFlex(r) = mean(X8(r, psthTime >= validStart(r) & psthTime < restEnd), 'omitnan');  okFlex(r) = true;
    end
    a = -c2c(r) + cfgS8.restAnch(1);  b = -c2c(r) + cfgS8.restAnch(2);
    if a >= psthTime(1) && b <= restEnd
        restAnch(r) = mean(X8(r, psthTime >= a & psthTime < b), 'omitnan');  okAnch(r) = true;
    end
end
restFixed = winMean8(cfgS8.restFixed(1), cfgS8.restFixed(2));
okFixed   = validStart <= cfgS8.restFixed(1) + 1e-9;
restDefs  = struct('name',  {'Resting ITI (primary)', sprintf('Fixed %g to %g s', cfgS8.restFixed), ...
                             sprintf('%g-%g s after ITI onset', cfgS8.restAnch - cfgS8.c2cOffset)}, ...
                   'x',     {restFlex, restFixed, restAnch}, ...
                   'clean', {okFlex, okFixed, okAnch});

rtPct = NaN(N8,1);                                       % RT percentile within mouse (0 = fastest), successful trials
for gI = 1:G
    ii = find(gM == gI & isS8);
    if numel(ii) >= 3, rtPct(ii) = (tiedrank(rt8(ii)) - 0.5) / numel(ii); end
end

%% -------------------- Mixed-effects models --------------------
outS8 = struct('label',    {'Optimal vs slower success', 'Optimal vs all other trials', 'Success vs premature lick', 'RT percentile (successes)'}, ...
               'resp',     {'optimal', 'optimal', 'success', 'rtPct'}, ...
               'succOnly', {true, false, false, true}, ...
               'binom',    {true, true, true, false});
res8 = {};
for rd = 1:numel(restDefs)
    cl = restDefs(rd).clean;
    zr = zWithin(restDefs(rd).x, cl);  zp = zWithin(prepAct, cl);
    c2 = cl & isfinite(zr) & isfinite(zp);
    if rd == 1, cohort8 = c2; end
    T8 = table(double(optm(c2)), double(isS8(c2)), rtPct(c2), zr(c2), zp(c2), categorical(m8(c2)), ...
        'VariableNames', {'optimal', 'success', 'rtPct', 'zRest', 'zPrep', 'mouse'});
    for oi = 1:numel(outS8)
        Tm = T8;  if outS8(oi).succOnly, Tm = T8(T8.success == 1, :); end
        nEv = height(Tm);  if outS8(oi).binom, nEv = sum(Tm.(outS8(oi).resp)); end
        if height(Tm) < 30 || (outS8(oi).binom && nEv < 5), continue; end
        f8 = [outS8(oi).resp ' ~ 1 + zRest + zPrep + (1|mouse)'];
        if outS8(oi).binom, mdl8 = fitglme(Tm, f8, 'Distribution', 'Binomial', 'FitMethod', 'Laplace');
        else,               mdl8 = fitlme(Tm, f8, 'FitMethod', 'ML'); end
        cn = mdl8.CoefficientNames;  ci8 = coefCI(mdl8);  cf = mdl8.Coefficients;
        iR = strcmp(cn, 'zRest');  iP = strcmp(cn, 'zPrep');
        [pDiff, fDiff, ~, df2Diff] = coefTest(mdl8, double(iP) - double(iR));        % Wald test, prep vs rest
        res8(end+1,:) = {restDefs(rd).name, outS8(oi).label, height(Tm), nEv, numel(unique(Tm.mouse)), ...
            cf.Estimate(iR), ci8(iR,1), ci8(iR,2), cf.tStat(iR), cf.DF(iR), cf.pValue(iR), ...
            cf.Estimate(iP), ci8(iP,1), ci8(iP,2), cf.tStat(iP), cf.DF(iP), cf.pValue(iP), ...
            fDiff, df2Diff, pDiff}; %#ok<SAGROW>
    end
end
ResS8 = cell2table(res8, 'VariableNames', {'RestWindow', 'Outcome', 'nTrials', 'nEvents', 'nMice', ...
    'bRest', 'ciRestLo', 'ciRestHi', 'tRest', 'dfRest', 'pRest', ...
    'bPrep', 'ciPrepLo', 'ciPrepHi', 'tPrep', 'dfPrep', 'pPrep', 'Fdiff', 'df2diff', 'pDiff'});
fprintf('\n===== Supplementary Figure 8: resting vs preparatory activity in the same trials (fiber %d) =====\n', fiberMD);
disp(ResS8);

% Preparatory activity alone (optimal vs slower success), in all successful trials and in
% successful trials with ITIs of at least 13 s
ccMask = {isS8, isS8 & validStart <= cfgS8.prepWin(1)};
ccName = {'all successful trials', sprintf('successes with ITI >= %g s', cfgS8.decayClear - cfgS8.c2cOffset - cfgS8.prepWin(1))};
for k = 1:2
    zq = zWithin(prepAct, ccMask{k});  ok = ccMask{k} & isfinite(zq);
    Tc = table(double(optm(ok)), zq(ok), categorical(m8(ok)), 'VariableNames', {'optimal', 'zPrep', 'mouse'});
    mc = fitglme(Tc, 'optimal ~ 1 + zPrep + (1|mouse)', 'Distribution', 'Binomial', 'FitMethod', 'Laplace');
    iP = strcmp(mc.CoefficientNames, 'zPrep');  cic = coefCI(mc);
    fprintf('Preparatory activity alone, %s: n = %d (%d optimal); b = %.2f (95%% CI %.2f to %.2f), OR = %.2f, t(%d) = %.2f, p = %.2g\n', ...
        ccName{k}, sum(ok), sum(optm(ok)), mc.Coefficients.Estimate(iP), cic(iP,1), cic(iP,2), exp(mc.Coefficients.Estimate(iP)), ...
        mc.Coefficients.DF(iP), mc.Coefficients.tStat(iP), mc.Coefficients.pValue(iP));
end

%% -------------------- Figure: panels b-d --------------------
showOut = {'Optimal vs slower success', 'Success vs premature lick'};
showLab = {'Optimal vs\newlineslower success', 'Success vs\newlinepremature lick'};
grpMask = {cohort8 & optm, cohort8 & isS8 & ~optm, cohort8 & ~isS8};
grpName = {'Optimal (RT < 20 ms)', 'Slower success (RT 20-500 ms)', 'Premature lick'};
if ~cfgS8.showPremature
    showOut = showOut(1);  showLab = showLab(1);  grpMask = grpMask(1:2);  grpName = grpName(1:2);
end
Xm = X8;  Xm(psthTime < validStart) = NaN;              % mask samples before the start of the resting window
plotT = psthTime >= -10 & psthTime <= 3;  tt = psthTime(plotT);
nContrib = NaN(numel(grpMask), numel(tt));

figure('Name', 'Supp Fig 8b-d - resting vs intrinsic preparatory activity', 'Color', 'w', 'Position', [60 60 1350 560]);
tl = tiledlayout(3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

% (b) trial-aligned activity
axB = nexttile(tl, 1, [2 1]); hold on;
yl = [-0.8 1.6];
patch([cfgS8.prepWin fliplr(cfgS8.prepWin)], yl([1 1 2 2]), col8{1}, 'FaceAlpha', 0.08, 'EdgeColor', 'none');
patch([-10 restEnd restEnd -10], yl([1 1 2 2]), col8{3}, 'FaceAlpha', 0.06, 'EdgeColor', 'none');
hL = gobjects(1, numel(grpMask));
for gI = 1:numel(grpMask)
    Y = Xm(grpMask{gI}, plotT);  nOk = sum(~isnan(Y), 1);  nContrib(gI,:) = nOk / size(Y,1);
    mu = mean(Y, 1, 'omitnan');  se = std(Y, 0, 1, 'omitnan') ./ sqrt(nOk);
    mu(nOk < 10) = NaN;  se(nOk < 10) = NaN;  okT = ~isnan(mu);       % hide time points with < 10 trials
    fill([tt(okT) fliplr(tt(okT))], [mu(okT) + se(okT) fliplr(mu(okT) - se(okT))], col8{gI}, 'FaceAlpha', 0.2, 'EdgeColor', 'none');
    hL(gI) = plot(tt, mu, 'Color', col8{gI}, 'LineWidth', 2);
    grpName{gI} = sprintf('%s (n = %d)', grpName{gI}, size(Y,1));
end
xline(0, 'k-', 'LineWidth', 1);  xline(cfgS8.goCue, 'k--', 'LineWidth', 1);
text(mean([-10 restEnd]), yl(2) - 0.08, 'pseudo-resting ITI', 'HorizontalAlignment', 'center', 'Color', [0.3 0.3 0.3]);
text(mean(cfgS8.prepWin), yl(2) - 0.08, 'intrinsic preparatory', 'HorizontalAlignment', 'center', 'Color', col8{1});
ylim(yl);  xlim([-10 3]);  set(axB, 'XTickLabel', [], 'FontSize', 11);
ylabel('MD\rightarrowdmPFC Ca^{2+} (z)');
legend(hL, grpName, 'Location', 'west', 'Box', 'off', 'FontSize', 10);
text(axB, -0.08, 1.02, 'b', 'Units', 'normalized', 'FontWeight', 'bold', 'FontSize', 15);
box off; hold off;

% (c) fraction of trials contributing at each time point
axC = nexttile(tl, 5); hold on;
for gI = 1:numel(grpMask), plot(tt, nContrib(gI,:), 'Color', col8{gI}, 'LineWidth', 1.5); end
xline(0, 'k-');  xline(cfgS8.goCue, 'k--');  xlim([-10 3]);  ylim([0 1.05]);
xlabel('Time from initial cue (s)');  ylabel({'Fraction of', 'trials'});  set(axC, 'FontSize', 11);
text(axC, -0.08, 1.08, 'c', 'Units', 'normalized', 'FontWeight', 'bold', 'FontSize', 15);
box off; hold off;

% (d) coefficients from the primary resting window
axD  = nexttile(tl, 2, [3 1]); hold on;
rows = find(strcmp(ResS8.RestWindow, restDefs(1).name) & ismember(ResS8.Outcome, showOut));
xHi  = max([ResS8.ciRestHi(rows); ResS8.ciPrepHi(rows)]);
xLo  = min([ResS8.ciRestLo(rows); ResS8.ciPrepLo(rows); 0]);
xRng = xHi - xLo;  xTxt = xHi + 0.32 * xRng;
for k = 1:numel(rows)
    r  = rows(k);  yk = find(strcmp(showOut, ResS8.Outcome{r}));
    yR = yk + 0.15;  yP = yk - 0.15;
    plot([ResS8.ciRestLo(r) ResS8.ciRestHi(r)], [yR yR], '-', 'Color', col8{3}, 'LineWidth', 2);
    hR = plot(ResS8.bRest(r), yR, 'o', 'MarkerEdgeColor', col8{3}, 'MarkerFaceColor', 'w', 'MarkerSize', 10, 'LineWidth', 1.8);
    plot([ResS8.ciPrepLo(r) ResS8.ciPrepHi(r)], [yP yP], '-', 'Color', col8{1}, 'LineWidth', 2);
    hP = plot(ResS8.bPrep(r), yP, 'o', 'MarkerEdgeColor', col8{1}, 'MarkerFaceColor', col8{1}, 'MarkerSize', 10);
    text(ResS8.ciRestHi(r) + 0.03*xRng, yR, sprintf('OR %.2f', exp(ResS8.bRest(r))), 'FontSize', 9, 'Color', col8{3});
    text(ResS8.ciPrepHi(r) + 0.03*xRng, yP, sprintf('OR %.2f', exp(ResS8.bPrep(r))), 'FontSize', 9, 'Color', col8{1});
    text(xTxt, yk, {sprintf('p_{diff} %s', strrep(fmtP(ResS8.pDiff(r)), 'p ', '')), sprintf('n = %d trials', ResS8.nTrials(r)), ...
        sprintf('%d events', ResS8.nEvents(r))}, 'FontSize', 10, 'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle');
end
xline(0, 'k:', 'LineWidth', 1);
set(axD, 'YTick', 1:numel(showOut), 'YTickLabel', showLab, 'YDir', 'reverse', 'FontSize', 12, 'TickLabelInterpreter', 'tex');
ylim([0.4 numel(showOut) + 0.6]);  xlim([xLo - 0.1*xRng, xTxt + 0.45*xRng]);
xlabel({'Effect per SD of Ca^{2+} (log-odds)', '\leftarrow less likely   |   more likely \rightarrow'});
legend([hR hP], {'Pseudo-resting ITI', 'Intrinsic preparatory (-4 to 0 s)'}, 'Location', 'southoutside', 'Box', 'off', 'FontSize', 11);
title(sprintf('Both windows in the same model (%d trials, %d mice)', sum(cohort8), numel(unique(m8(cohort8)))), 'FontWeight', 'normal');
text(axD, -0.02, 1.02, 'd', 'Units', 'normalized', 'FontWeight', 'bold', 'FontSize', 15);
box off; hold off;

%% -------------------- Values for the figure legend --------------------
fprintf('\n===== Supplementary Figure 8 legend values (primary resting window) =====\n');
fprintf('Cohort: %d trials from %d mice (%d successful, %d optimal, %d slower successful, %d premature licks); ITI %.1f-%.1f s\n', ...
    sum(cohort8), numel(unique(m8(cohort8))), sum(cohort8 & isS8), sum(cohort8 & optm), sum(cohort8 & isS8 & ~optm), ...
    sum(cohort8 & ~isS8), min(iti8(cohort8)), max(iti8(cohort8)));
for r = rows'
    fprintf(['%s (n = %d trials, %d events): preparatory OR = %.2f (95%% CI %.2f to %.2f), t(%d) = %.2f, p = %.2g; ', ...
             'resting OR = %.2f (95%% CI %.2f to %.2f), t(%d) = %.2f, p = %.2g; prep vs rest Wald F(1,%d) = %.2f, p = %.2g\n'], ...
        ResS8.Outcome{r}, ResS8.nTrials(r), ResS8.nEvents(r), ...
        exp(ResS8.bPrep(r)), exp(ResS8.ciPrepLo(r)), exp(ResS8.ciPrepHi(r)), ResS8.dfPrep(r), ResS8.tPrep(r), ResS8.pPrep(r), ...
        exp(ResS8.bRest(r)), exp(ResS8.ciRestLo(r)), exp(ResS8.ciRestHi(r)), ResS8.dfRest(r), ResS8.tRest(r), ResS8.pRest(r), ...
        ResS8.df2diff(r), ResS8.Fdiff(r), ResS8.pDiff(r));
end
fprintf('\n');

%% =====================================================================================
%% Supplementary Figure 9: MD->dmPFC activity for fast versus slow trials across RT thresholds (panels a-g)
%% =====================================================================================
% For each threshold X (10, 20, 30, 40, 50, 75 and 100 ms; panels a-g), successful trials are
% split into fast (0 <= RT < X) and slow (X <= RT <= 500 ms) trials.
%   Left   Trial-aligned activity (mean and s.e.m. across trials) for fast and slow trials
%   Right  Hedges' g (fast minus slow) in the intrinsic (-4 to 0 s) and extrinsic (0 to 2 s)
%          periods with 95% CIs and two-sample t-test p-values
% Hedges' g and the t-test use all trial x time-sample values in each period. The analytic
% 95% CI is computed from the large-sample variance of g with the same values as
% observations.

%% -------------------- Settings --------------------
cfgS9.thresholds = [0.01 0.02 0.03 0.04 0.05 0.075 0.1]; % fast/slow boundary (s), panels a-g
cfgS9.xLimG      = 0.2;                                  % forest-plot x-axis = [-xLimG, xLimG]
cfgS9.autoWidenX = false;                                % true: widen the x-axis if any CI falls outside it
rowS9 = {'Intrinsic period (-4 to 0 s)', 'Extrinsic period (0 to 2 s)'};
colS9 = {[0.85 0.15 0.55], [0.93 0.60 0.20]};            % intrinsic, extrinsic
nThr  = numel(cfgS9.thresholds);

%% -------------------- Statistics --------------------
gS9 = nan(nThr,2);  ciS9 = nan(nThr,2,2);  pS9 = nan(nThr,2);  tS9 = nan(nThr,2);  dfS9 = nan(nThr,2);
nS9 = zeros(nThr,2);  fastS9 = cell(nThr,1);  slowS9 = cell(nThr,1);
for k = 1:nThr
    thr = cfgS9.thresholds(k);
    fastS9{k} = RT >= 0   & RT <  thr;
    slowS9{k} = RT >= thr & RT <= slowRT(2);
    nS9(k,:)  = [sum(fastS9{k}) sum(slowS9{k})];
    for w = 1:2
        ZF = PS(fastS9{k}, winIE{w}, fiberMD);           % [trials x time samples]
        ZS = PS(slowS9{k}, winIE{w}, fiberMD);
        gS9(k,w) = hg(ZF, ZS);
        [~, pS9(k,w), ~, st] = ttest2(ZF(:), ZS(:));     % two-sided two-sample t-test
        tS9(k,w) = st.tstat;  dfS9(k,w) = st.df;
        ciS9(k,w,:) = ciG(gS9(k,w), sum(~isnan(ZF(:))), sum(~isnan(ZS(:))));
    end
end

%% -------------------- Plot --------------------
L = cfgS9.xLimG;
if any(abs(ciS9(:)) > L)
    if cfgS9.autoWidenX
        L = 1.1 * max(abs(ciS9(:)));
    else
        warning('%d CI bounds fall outside [-%.2f, %.2f] and are clipped (largest |bound| = %.3f).', ...
            sum(abs(ciS9(:)) > L), L, L, max(abs(ciS9(:))));
    end
end
xl = [-L L];
figure('Name', 'Supp Fig 9 - fast vs slow across RT thresholds', 'Position', [50 50 1300 1500]);
for k = 1:nThr
    thrMs = 1000 * cfgS9.thresholds(k);

    % Left: trial-aligned activity
    subplot(nThr, 2, 2*k - 1); hold on;
    yLo = yLimTrace(1);  yHi = yLimTrace(2);
    grp = {fastS9{k}, slowS9{k}};  colT = {'b', 'r'};  hT = gobjects(1,2);
    for gI = 1:2
        X  = PS(grp{gI}, :, fiberMD);
        mu = mean(X, 1, 'omitnan');
        se = std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));    % s.e.m. across trials
        fill([psthTime, fliplr(psthTime)], [mu + se, fliplr(mu - se)], colT{gI}, 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        hT(gI) = plot(psthTime, mu, colT{gI});
        yLo = min(yLo, min(mu - se));  yHi = max(yHi, max(mu + se));
    end
    xline(0, 'k-'); xline(2, 'k--'); xline(2.5, 'k--');
    xlabel('Time (s)'); ylabel('z-score'); xlim([-10 10]); ylim([yLo yHi]);
    legend(hT, {sprintf('RT 0-%gms', thrMs), sprintf('RT %g-%gms', thrMs, 1000*slowRT(2))}, 'Location', 'northwest', 'Box', 'off');
    title(sprintf('%c   n = %d vs %d trials', 'a' + k - 1, nS9(k,1), nS9(k,2)), 'FontWeight', 'normal');
    box off; hold off;

    % Right: Hedges' g with 95% CI
    subplot(nThr, 2, 2*k); hold on;
    xline(0, 'k-', 'LineWidth', 1);
    for w = 1:2
        plot(squeeze(ciS9(k,w,:)), [w w], '-', 'Color', colS9{w}, 'LineWidth', 2);
        plot(gS9(k,w), w, 's', 'MarkerSize', 9, 'MarkerFaceColor', colS9{w}, 'MarkerEdgeColor', colS9{w});
        text(xl(2) + 0.02*diff(xl), w, fmtP(pS9(k,w)), 'HorizontalAlignment', 'left', 'Clipping', 'off', 'Color', colS9{w});
    end
    xlim(xl);  ylim([0.5 2.5]);
    set(gca, 'YDir', 'reverse', 'YTick', [1 2], 'YTickLabel', rowS9, 'XTick', round(linspace(-L, L, 5), 3));
    xlabel(sprintf('Effect size (Hedges'' g) between fast (RT 0-%gms) and slow (RT %g-%gms) trials', thrMs, thrMs, 1000*slowRT(2)));
    box off; hold off;
end

%% -------------------- Values for the figure legend --------------------
fprintf('\n===== Supplementary Figure 9 legend values (analytic CIs) =====\n');
for k = 1:nThr
    thrMs = 1000 * cfgS9.thresholds(k);
    fprintf('(%c) RT 0-%g ms (n = %d) vs %g-%g ms (n = %d) | intrinsic: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g | extrinsic: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g\n', ...
        'a' + k - 1, thrMs, nS9(k,1), thrMs, 1000*slowRT(2), nS9(k,2), ...
        gS9(k,1), ciS9(k,1,1), ciS9(k,1,2), dfS9(k,1), tS9(k,1), pS9(k,1), ...
        gS9(k,2), ciS9(k,2,1), ciS9(k,2,2), dfS9(k,2), tS9(k,2), pS9(k,2));
end
fprintf('\n');

%% =====================================================================================
%% Supplementary Figure 10: Fast versus slow trials in MD->dmPFC axons and MD cell bodies (panels a-i)
%% =====================================================================================
% For each panel, fast trials are successful trials with RT in a 10-ms window
% ([0,10), [5,15), ..., [40,50) ms; panels a-i) and slow trials are successful trials with
% RT from the median RT of all successful trials to 500 ms. For each fiber (MD->dmPFC and MD)
% and period (intrinsic, -4 to 0 s; extrinsic, 0 to 2 s), the panel shows Hedges' g
% (fast minus slow) with its 95% CI and the two-sample t-test p-value.
% Hedges' g and the t-test use all trial x time-sample values in each period. The analytic
% 95% CI is computed from the large-sample variance of g with the same values as
% observations.

%% -------------------- Settings --------------------
cfgS10.fastStarts = 0:0.005:0.04;           % start of each 10-ms fast RT window (s), panels a-i
cfgS10.fastWidth  = 0.01;                   % width of the fast RT window (s)
cfgS10.xLimG      = 0.4;                    % x-axis = [-xLimG, xLimG] for every panel
cfgS10.autoWidenX = false;                  % true: widen the x-axis if any CI falls outside it
rowS10 = {'Intrinsic period', 'Extrinsic period'};
fibS10 = {'MD\rightarrowdmPFC', 'MD'};
colS10 = [0 0 0; 0.85 0.1 0.1];             % fiber 1 black, fiber 2 red
yGap   = 0.16;                              % offset of each fiber's line from its row tick

slowStart = median(RT, 'omitnan');          % slow trials: median RT to 500 ms
slowIdx   = find(RT >= slowStart & RT <= slowRT(2));
nSlow     = numel(slowIdx);
nP        = numel(cfgS10.fastStarts);

%% -------------------- Statistics --------------------
gS10 = nan(nP,2,2);  ciS10 = nan(nP,2,2,2);  pS10 = nan(nP,2,2);  tS10 = nan(nP,2,2);  dfS10 = nan(nP,2,2);   % panel, period, fiber
nFast = nan(nP,1);
for k = 1:nP
    fIdx = find(RT >= cfgS10.fastStarts(k) & RT < cfgS10.fastStarts(k) + cfgS10.fastWidth);
    nF = numel(fIdx);  nFast(k) = nF;
    Z = cell(2,2,2);                                  % {period, fiber, 1 = fast / 2 = slow}
    for w = 1:2
        for f = 1:2
            Z{w,f,1} = PS(fIdx,    winIE{w}, f);
            Z{w,f,2} = PS(slowIdx, winIE{w}, f);
            gS10(k,w,f) = hg(Z{w,f,1}, Z{w,f,2});
            [~, pS10(k,w,f), ~, st] = ttest2(Z{w,f,1}(:), Z{w,f,2}(:));   % two-sided two-sample t-test
            tS10(k,w,f) = st.tstat;  dfS10(k,w,f) = st.df;
            ciS10(k,w,f,:) = ciG(gS10(k,w,f), sum(~isnan(Z{w,f,1}(:))), sum(~isnan(Z{w,f,2}(:))));
        end
    end
end

%% -------------------- Plot --------------------
L = cfgS10.xLimG;
if any(abs(ciS10(:)) > L)
    if cfgS10.autoWidenX
        L = 1.1 * max(abs(ciS10(:)));
    else
        warning('%d CI bounds fall outside [-%.2f, %.2f] and are clipped (largest |bound| = %.3f).', ...
            sum(abs(ciS10(:)) > L), L, L, max(abs(ciS10(:))));
    end
end
xl = [-L L];
figure('Name', 'Supp Fig 10 - Hedges g, MD->dmPFC vs MD', 'Position', [50 50 1250 800]);
for k = 1:nP
    r = floor((k-1)/3);  c = mod(k-1, 3);
    ax = axes('Position', [0.12 + c*0.30, 0.08 + (2-r)*0.30, 0.15, 0.17]);
    hold on;  xline(0, 'k-', 'LineWidth', 1);
    hLeg = gobjects(1,2);
    for w = 1:2
        for f = 1:2
            yy = w + (2*f - 3) * yGap;                % fiber 1 above, fiber 2 below each row tick
            plot(squeeze(ciS10(k,w,f,:)), [yy yy], '-', 'Color', colS10(f,:), 'LineWidth', 2);
            hp = plot(gS10(k,w,f), yy, 's', 'MarkerSize', 7, 'MarkerFaceColor', colS10(f,:), 'MarkerEdgeColor', colS10(f,:));
            text(xl(2) + 0.03*diff(xl), yy, fmtP(pS10(k,w,f)), 'HorizontalAlignment', 'left', 'Clipping', 'off', ...
                'Color', colS10(f,:), 'FontSize', 8);
            if w == 1, hLeg(f) = hp; end
        end
    end
    xlim(xl);  ylim([0.5 2.5]);
    set(ax, 'YDir', 'reverse', 'YTick', [1 2], 'YTickLabel', rowS10, 'XTick', round(linspace(-L, L, 5), 2), 'FontSize', 8, ...
        'Clipping', 'on');
    xlabel(sprintf('Effect size (Hedges'' g) between\nfast (RT %.0f-%.0fms) and slow (RT %.0f-%.0fms) trials', ...
        1000*cfgS10.fastStarts(k), 1000*(cfgS10.fastStarts(k) + cfgS10.fastWidth), 1000*slowStart, 1000*slowRT(2)), 'FontSize', 8);
    title(sprintf('%c', 'a' + k - 1), 'FontSize', 10);
    legend(hLeg, fibS10, 'Location', 'southwest', 'Box', 'off', 'FontSize', 8);
    box off;  hold off;
end

%% -------------------- Values for the figure legend --------------------
fprintf('\n===== Supplementary Figure 10 legend values (analytic CIs) =====\n');
fprintf('Slow trials: RT %.1f-%.0f ms (n = %d)\n', 1000*slowStart, 1000*slowRT(2), nSlow);
for k = 1:nP
    fprintf('(%c) fast RT %.0f-%.0f ms (n = %d)\n', 'a' + k - 1, 1000*cfgS10.fastStarts(k), ...
        1000*(cfgS10.fastStarts(k) + cfgS10.fastWidth), nFast(k));
    for w = 1:2
        for f = 1:2
            fprintf('    %s, %s: g = %.3f (95%% CI %.3f to %.3f), t(%d) = %.2f, p = %.2g\n', ...
                rowS10{w}, strrep(fibS10{f}, '\rightarrow', '->'), gS10(k,w,f), ciS10(k,w,f,1), ciS10(k,w,f,2), ...
                dfS10(k,w,f), tS10(k,w,f), pS10(k,w,f));
        end
    end
end
fprintf('\n');

%% =====================================================================================
%% Supplementary Figure 11: MD->dmPFC activity in successful and unsuccessful trials (panels a-c)
%% =====================================================================================
% Trial groups
%   Fast RTs      successful trials, 0 <= RT < 20 ms
%   Slow RTs      successful trials, 20 <= RT <= 500 ms
%   Near misses   unsuccessful trials with the first lick > 1.9 s after the initial cue,
%                 i.e. within 100 ms before the go cue
%   False starts  unsuccessful trials with the first lick < 0.1 s after the initial cue
% Panels
%   a  Trial-aligned activity (mean and s.e.m. across trials) for the four groups
%   b  Per-trial mean activity in the intrinsic period (-4 to 0 s)
%   c  Per-trial mean activity in the extrinsic period (0 to 2 s)
%   Violins, kernel density of per-trial means (trimmed to the data range); dots, individual
%   trials; black line, mean; white circle, median. Groups are compared with two-sided
%   two-sample t-tests on all trial x time-sample values in each period.

%% -------------------- Settings --------------------
cfgS11.nearMissThr  = 1.9;                  % near miss: first lick > 1.9 s after the initial cue
cfgS11.falseThr     = 0.1;                  % false start: first lick < 0.1 s after the initial cue
cfgS11.addOneIntr   = true;                 % add 1 to intrinsic-period values in panel b (display only;
                                            % does not affect the t-tests)
cfgS11.pairs        = [1 2; 1 3; 1 4];      % comparisons tested and printed (fast vs each other group)
cfgS11.showBrackets = true;                 % draw significance brackets for cfgS11.pairs
cfgS11.halfW        = 0.4;                  % maximum half-width of each violin

grpS11  = {'Fast RTs', 'Slow RTs', 'Near Misses', 'False Starts'};
colS11  = [0 0 1; 1 0 0; 0 0.7 0; 1 0 1];
perS11  = {'intrinsic (-4 to 0 s)', 'extrinsic (0 to 2 s)'};
yLabS11 = {'Intrinsic period normalized mean z-score (-4 to 0 s)', 'Extrinsic period mean z-score (0 to 2 s)'};
if ~cfgS11.addOneIntr, yLabS11{1} = 'Intrinsic period mean z-score (-4 to 0 s)'; end
addOne = [double(cfgS11.addOneIntr) 0];
starFn = @(p) [repmat('***', 1, double(p < 0.001)), repmat('**', 1, double(p >= 0.001 & p < 0.01)), ...
               repmat('*', 1, double(p >= 0.01 & p < 0.05)), repmat('n.s.', 1, double(p >= 0.05))];

%% -------------------- Trial groups --------------------
RTu = combinedRTToneUnsuccessful(:);
PSu = combinedPsthWithoutSecondMatrix;
assert(numel(RTu) == size(PSu,1), 'Unsuccessful RTs and activity matrix have different numbers of trials.');
mskS11 = {fastMask, slowMask, RTu > cfgS11.nearMissThr, RTu < cfgS11.falseThr};
srcS11 = {PS, PS, PSu, PSu};
nGrp   = numel(grpS11);
nS11   = cellfun(@sum, mskS11);
fprintf('[S11] n trials: Fast %d, Slow %d, Near Miss %d, False Start %d (total %d)\n', nS11, sum(nS11));

%% -------------------- Panel a: trial-aligned activity --------------------
figure('Name', 'Supp Fig 11a - trial-aligned activity by trial outcome');
for f = 1:numfibers
    subplot(numfibers, 1, f); hold on;
    yLo = yLimTrace(1);  yHi = yLimTrace(2);  hTr = gobjects(1, nGrp);
    for gI = 1:nGrp
        X  = srcS11{gI}(mskS11{gI}, :, f);
        mu = mean(X, 1, 'omitnan');
        se = std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));    % s.e.m. across trials
        fill([psthTime, fliplr(psthTime)], [mu + se, fliplr(mu - se)], colS11(gI,:), 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        hTr(gI) = plot(psthTime, mu, 'Color', colS11(gI,:));
        yLo = min(yLo, min(mu - se));  yHi = max(yHi, max(mu + se));
    end
    xline(0, 'k-', 'LineWidth', 2); xline(2, 'k--', 'LineWidth', 2); xline(2.5, 'k--', 'LineWidth', 2);
    xlabel('Time (s)'); ylabel('z-score'); ylim([yLo yHi]);
    legend(hTr, arrayfun(@(i) sprintf('%s (n = %d)', grpS11{i}, nS11(i)), 1:nGrp, 'UniformOutput', false), ...
        'Location', 'northwest', 'Box', 'off');
    title(sprintf('Fiber %d', f), 'FontWeight', 'normal');
    box off; hold off;
end

%% -------------------- Statistics --------------------
nPair = size(cfgS11.pairs, 1);
pS11 = nan(2, nPair);  tS11 = nan(2, nPair);  dfS11 = nan(2, nPair);
trialMeans = cell(2, nGrp);  meanZ = nan(2, nGrp);
for w = 1:2
    smp = cell(1, nGrp);
    for gI = 1:nGrp
        X = srcS11{gI}(mskS11{gI}, winIE{w}, fiberMD);   % [trials x time samples]
        smp{gI} = X(:);
        trialMeans{w,gI} = mean(X, 2, 'omitnan');
        meanZ(w,gI) = mean(trialMeans{w,gI}, 'omitnan');
    end
    for q = 1:nPair
        [~, pS11(w,q), ~, st] = ttest2(smp{cfgS11.pairs(q,1)}, smp{cfgS11.pairs(q,2)});
        tS11(w,q) = st.tstat;  dfS11(w,q) = st.df;
    end
end

fprintf('\n===== Supplementary Figure 11: comparisons with fast trials (two-sided two-sample t-tests, fiber %d) =====\n', fiberMD);
for w = 1:2
    fprintf('%s period | mean z-score: Fast %.3f, Slow %.3f, Near Miss %.3f, False Start %.3f\n', perS11{w}, meanZ(w,:));
    for q = 1:nPair
        gA = cfgS11.pairs(q,1);  gB = cfgS11.pairs(q,2);
        fprintf('    %s vs %s: t(%d) = %.2f, p = %.2g (%s)\n', grpS11{gA}, grpS11{gB}, dfS11(w,q), tS11(w,q), pS11(w,q), starFn(pS11(w,q)));
    end
end
if cfgS11.addOneIntr
    fprintf('Panel b shows intrinsic-period values + 1 (mean plotted values: %.3f %.3f %.3f %.3f)\n', meanZ(1,:) + 1);
end

%% -------------------- Panels b, c: per-trial means --------------------
rng(1);                                                          % reproducible jitter
figure('Name', 'Supp Fig 11b,c - per-trial mean activity', 'Position', [100 100 1000 450]);
for w = 1:2
    subplot(1, 2, w); hold on;
    vAll = [];
    for gI = 1:nGrp
        v = trialMeans{w,gI} + addOne(w);  v = v(~isnan(v));  vAll = [vAll; v]; %#ok<AGROW>
        if numel(v) >= 3
            [fD, xi] = ksdensity(v);  fD = fD(:)';  xi = xi(:)';
            keep = xi >= min(v) & xi <= max(v);  fD = fD(keep);  xi = xi(keep);
            fD = fD / max(fD) * cfgS11.halfW;
            fill([gI - fD, fliplr(gI + fD)], [xi, fliplr(xi)], colS11(gI,:), 'FaceAlpha', 0.35, ...
                'EdgeColor', colS11(gI,:), 'LineWidth', 1.2);
        end
        scatter(gI + (rand(size(v)) - 0.5) * 0.3, v, 8, colS11(gI,:), 'filled', 'MarkerFaceAlpha', 0.25);
        plot(gI + [-0.3 0.3], [mean(v) mean(v)], 'k-', 'LineWidth', 2);                      % mean
        plot(gI, median(v), 'o', 'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k', 'MarkerSize', 6);   % median
    end
    if cfgS11.showBrackets
        yTop = max(vAll);  step = 0.08 * (max(vAll) - min(vAll));
        for q = 1:nPair
            gA = cfgS11.pairs(q,1);  gB = cfgS11.pairs(q,2);  yb = yTop + q * step;
            plot([gA gA gB gB], [yb - step/4, yb, yb, yb - step/4], 'k-', 'LineWidth', 1);
            text(mean([gA gB]), yb, starFn(pS11(w,q)), 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
        end
    end
    set(gca, 'XTick', 1:nGrp, 'XTickLabel', arrayfun(@(i) sprintf('%s\\newline(n=%d)', grpS11{i}, nS11(i)), 1:nGrp, 'UniformOutput', false));
    xlim([0.4 nGrp + 0.6]);
    ylabel(yLabS11{w});
    title(sprintf('%c', 'b' + w - 1), 'FontWeight', 'bold');
    box off; hold off;
end

%% -------------------- Trial counts per mouse --------------------
nPerMouseU = cellfun(@(m) numel(combinedRTToneUnsuccessful_struct.(m)), mice);
if sum(nPerMouseU) == numel(RTu)
    mouseU  = repelem((1:numel(mice))', nPerMouseU(:));
    mouseOf = {mouseID, mouseID, mouseU, mouseU};
    cntS11  = zeros(numel(mice), nGrp);
    for gI = 1:nGrp
        cntS11(:,gI) = accumarray(mouseOf{gI}(mskS11{gI}), 1, [numel(mice) 1]);
    end
    fprintf('\n===== Supplementary Figure 11: trial counts per mouse =====\n');
    disp(array2table(cntS11, 'VariableNames', {'Fast', 'Slow', 'NearMiss', 'FalseStart'}, 'RowNames', mice(:)));
else
    warning('Per-mouse unsuccessful-trial counts do not match the pooled total; per-mouse table skipped.');
end
