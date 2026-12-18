function test
% Bpod protocol for the mouse instructed delay task: test and fiber
% photometry recording sessions.
%
% Trial structure (state names as saved in SessionData.RawEvents)
%   ITI          inter-trial interval of 11-21 s, taken in order from a fixed
%                pseudorandom sequence; a sync pulse is sent at ITI onset
%   firsttone    initial cue: ~3.3 kHz tone for 2 s (global timer 2)
%   Reward       go cue onset: initial cue off, ~5 kHz go cue on (global
%                timer 3), water valve open for the time that delivers 7 uL
%   secondtone   valve closed; the go cue continues for 0.5 s
%   toneoff      go cue off
%   WaitForPoke  waits for a lick, without a time limit
%   Drinking     3 s, then the trial ends and the next ITI begins
% Licks during the ITI and the initial cue have no programmed consequence.
% Trials are classified offline from the lick times.
%
% Hardware
%   Bpod State Machine r2. Optical lickometer on port 1 (Port1In = lick,
%   valve 1 = water). Piezo speaker on BNC output 1. Bpod Analog Output
%   Module with WavePlayer firmware, paired as WavePlayer1 in the Bpod
%   console, sending the sync pulse at ITI onset.
%
% Data used by the analysis code (SessionData.RawEvents.Trial{i})
%   States.ITI                 ITI start and end (s from trial start)
%   Events.GlobalTimer2_Start  initial cue onset
%   Events.GlobalTimer3_Start  go cue onset
%   Events.Port1In             lick times
%
% Adapted from the Operant example protocol of Bpod_Gen2 (Sanworks LLC;
% GNU General Public License v3).

global BpodSystem

%% Settings
S = BpodSystem.ProtocolSettings;   % settings file selected in the launch manager
if isempty(fieldnames(S))          % no settings file: use the defaults
    S.GUI.RewardAmount = 7;          % water per trial (uL)
    S.GUI.firsttoneduration = 2;     % initial cue (s)
    S.GUI.secondtoneduration = 0.5;  % go cue after the valve closes (s); total go cue = valve time + 0.5 s
    S.GUI.ITI = 15;                  % replaced on every trial by the next value of itiSequence
    S.GUI.Drinking = 3;              % drinking period after the lick (s)
end
ValveTime = GetValveTimes(S.GUI.RewardAmount, 1);   % valve 1 opening time for RewardAmount, from the calibration file (s)

%% Trial list
MaxTrials = 1000;

% Fixed pseudorandom sequence of 130 whole-second ITIs (11-21 s), repeated
% 8 times. Every session starts from the first value.
itiSequence = [ ...
    18 12 16 16 15 17 14 19 11 13 19 15 19 ...
    12 21 16 20 19 13 17 16 15 11 15 11 12 ...
    21 11 20 19 13 17 19 17 13 12 14 16 15 ...
    20 14 20 21 15 15 11 18 14 16 11 16 13 ...
    19 21 14 21 17 11 11 21 12 12 17 14 20 ...
    18 12 19 19 19 13 14 19 21 19 16 14 14 ...
    17 20 21 16 15 11 11 13 11 21 11 18 11 ...
    14 12 11 17 20 12 21 21 18 12 11 16 20 ...
    13 18 15 11 15 18 15 12 20 14 15 19 19 ...
    15 18 20 16 19 16 15 11 19 12 20 15 21 ...
    ];
itiSequence = repmat(itiSequence, 1, 8);

TrialTypes = 3 * ones(1, MaxTrials);
BpodSystem.Data.TrialTypes = [];   % filled in as trials are completed

%% WavePlayer module: sync pulse at ITI onset
if ~isfield(BpodSystem.ModuleUSB, 'WavePlayer1')
    error('Pair the WavePlayer1 module with its USB port in the Bpod console before running this protocol.');
end
W = BpodWavePlayer(BpodSystem.ModuleUSB.WavePlayer1);   % USB serial port of the module
W.SamplingRate = 1000;       % Hz
W.OutputRange = '0V:5V';
W.BpodEvents{1} = 'On';      % send playback onset and offset events on channels 1 and 2 to the state machine
W.BpodEvents{2} = 'On';
W.loadWaveform(1, 5);        % waveform 1 = a single 5-V sample
% Channel 1 loops waveform 1 for 0.25 s, giving a 0.25-s, 5-V pulse. Channel 2
% is not looped and plays waveform 1 once.
W.LoopDuration(1) = 0.25;
W.LoopMode{1} = 'On';

%% Outcome plot and plugins
BpodSystem.ProtocolFigures.OutcomePlotFig = figure('Position', [50 540 1000 250], 'name', 'Outcome plot', ...
    'numbertitle', 'off', 'MenuBar', 'none', 'Resize', 'off');
BpodSystem.GUIHandles.OutcomePlot = axes('Position', [.075 .3 .89 .6]);
TrialTypeOutcomePlot(BpodSystem.GUIHandles.OutcomePlot, 'init', TrialTypes);
BpodNotebook('init');          % notebook for manual annotations, saved with the data
BpodParameterGUI('init', S);   % parameter window

%% Main trial loop
for currentTrial = 1:MaxTrials
    S.GUI.ITI = itiSequence(currentTrial);
    S = BpodParameterGUI('sync', S);   % shows this trial's ITI and applies any edits made in the parameter window

    sma = NewStateMachine();

    % Tones: looping global timers that send a pulse train from BNC output 1 to
    % the piezo speaker. The pulse period is set by Duration + LoopInterval and
    % runs in whole 100-us state machine cycles, giving the ~3.3 kHz initial
    % cue (timer 2) and ~5 kHz go cue (timer 3). Timer events for each loop
    % cycle are disabled.
    sma = SetGlobalTimer(sma, 'TimerID', 2, 'Duration', 0.0000001, 'OnsetDelay', 0, ...
        'Channel', 'BNC1', 'OnLevel', 1, 'OffLevel', 0, ...
        'Loop', 1, 'SendGlobalTimerEvents', 0, 'LoopInterval', 1/5000);
    sma = SetGlobalTimer(sma, 'TimerID', 3, 'Duration', 0.0000001, 'OnsetDelay', 0, ...
        'Channel', 'BNC1', 'OnLevel', 1, 'OffLevel', 0, ...
        'Loop', 1, 'SendGlobalTimerEvents', 0, 'LoopInterval', 1/20000);

    sma = AddState(sma, 'Name', 'ITI', ...
        'Timer', S.GUI.ITI, ...
        'StateChangeConditions', {'Tup', 'firsttone'}, ...
        'OutputActions', {'WavePlayer1', ['P' 3 0]});   % sync pulse: play waveform 1 (index 0) on channels 1 and 2 (bitmask 3)
    sma = AddState(sma, 'Name', 'firsttone', ...
        'Timer', S.GUI.firsttoneduration, ...
        'StateChangeConditions', {'Tup', 'Reward'}, ...
        'OutputActions', {'GlobalTimerTrig', 2});       % initial cue on
    sma = AddState(sma, 'Name', 'Reward', ...
        'Timer', ValveTime, ...
        'StateChangeConditions', {'Tup', 'secondtone'}, ...
        'OutputActions', {'GlobalTimerCancel', 2, 'ValveState', 1, 'GlobalTimerTrig', 3});   % initial cue off, valve open, go cue on
    sma = AddState(sma, 'Name', 'secondtone', ...
        'Timer', S.GUI.secondtoneduration, ...
        'StateChangeConditions', {'Tup', 'toneoff'}, ...
        'OutputActions', {});                           % valve closed, go cue continues
    sma = AddState(sma, 'Name', 'toneoff', ...
        'Timer', 0, ...
        'StateChangeConditions', {'Tup', 'WaitForPoke'}, ...
        'OutputActions', {'GlobalTimerCancel', 3});     % go cue off
    sma = AddState(sma, 'Name', 'WaitForPoke', ...
        'Timer', 0, ...
        'StateChangeConditions', {'Port1In', 'Drinking'}, ...
        'OutputActions', {});                           % no time limit
    sma = AddState(sma, 'Name', 'Drinking', ...
        'Timer', S.GUI.Drinking, ...
        'StateChangeConditions', {'Tup', 'exit'}, ...
        'OutputActions', {});

    SendStateMachine(sma);
    RawEvents = RunStateMachine;

    if ~isempty(fieldnames(RawEvents))                       % trial data were returned
        BpodSystem.Data = AddTrialEvents(BpodSystem.Data, RawEvents);
        BpodSystem.Data = BpodNotebook('sync', BpodSystem.Data);
        BpodSystem.Data.TrialSettings(currentTrial) = S;     % settings used on this trial, including its ITI
        BpodSystem.Data.TrialTypes(currentTrial) = TrialTypes(currentTrial);
        UpdateOutcomePlot(TrialTypes, BpodSystem.Data);
        SaveBpodSessionData;
    end

    HandlePauseCondition;                                    % waits here while the protocol is paused
    if BpodSystem.Status.BeingUsed == 0                      % protocol stopped from the Bpod console
        return
    end
end
end

function UpdateOutcomePlot(TrialTypes, Data)
% Updates the outcome plot: 1 = the trial reached the Drinking state, 3 = it did not.
global BpodSystem
Outcomes = zeros(1, Data.nTrials);
for x = 1:Data.nTrials
    if ~isnan(Data.RawEvents.Trial{x}.States.Drinking(1))
        Outcomes(x) = 1;
    else
        Outcomes(x) = 3;
    end
end
TrialTypeOutcomePlot(BpodSystem.GUIHandles.OutcomePlot, 'update', Data.nTrials + 1, TrialTypes, Outcomes);
end
