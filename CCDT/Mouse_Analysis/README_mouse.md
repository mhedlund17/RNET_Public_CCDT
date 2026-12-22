# Mouse experiments: behavioral protocols and fiber photometry analysis

This repository contains the code for the mouse experiments in *Intrinsic mental preparation as a distinct cognitive phenomenon associated with thalamoprefrontal circuit engagement across species* (Hedlund, Sadeghzadeh et al.): the Bpod protocols used to train and test the mice, the fiber photometry acquisition software, and the MATLAB code that processes the recordings and generates the mouse figures (Figures 5 and 6; Supplementary Figures 8b–d, 9, 10 and 11).

## Repository contents

| File or folder | Description |
|---|---|
| `MFPanalysis.m` | Main analysis script. Processes all recording sessions, generates the figure panels and prints the statistics reported in the figure legends. |
| `processDataForExperiment_zscored.m` | Function called by `MFPanalysis.m` to preprocess one recording session. |
| `train_one_tone.m`, `train_two_tones.m`, `test.m` | Bpod protocols for training and for test and recording sessions. |
| `multifiber-master/` | Fiber photometry acquisition software, with its own README. |
| `manuscript_pseudocode_mouse.txt` | Pseudocode of the protocols, preprocessing and analyses. |

## System requirements

**Analysis**

- MATLAB R2019b or later with the Statistics and Machine Learning Toolbox.
- Tested with MATLAB R2025b (Statistics and Machine Learning Toolbox 25.2) on macOS.
- No non-standard hardware is required.

**Behavioral protocols**

- Bpod_Gen2 software (Sanworks) in MATLAB.
- Non-standard hardware: Bpod State Machine r2, Bpod Analog Output Module with WavePlayer firmware, optical lickometer with water valve, and piezoelectric speaker.

**Fiber photometry acquisition**

- See the README in `multifiber-master/`.

## Installation guide

1. Download the repository from GitHub (`git clone https://github.com/mhedlund17/RNET_Public_CCDT.git`) or the archived version from Zenodo (<https://doi.org/10.5281/zenodo.24483889>).
2. Keep `MFPanalysis.m` and `processDataForExperiment_zscored.m` in the same folder. The script adds this folder to the MATLAB path.
3. To run the behavioral protocols, place each protocol in a folder of the same name in the Bpod protocols folder (for example, `Bpod Local/Protocols/test/test.m`), pair the WavePlayer module as `WavePlayer1` in the Bpod console and calibrate the water valve.

Installation takes a few minutes, not including MATLAB.

## Demo

The demo reproduces the mouse figures from the published data.

1. Download the mouse data from Figshare (<https://doi.org/10.6084/m9.figshare.31945881>) and arrange them as shown below.
2. Open `MFPanalysis.m`, set `basePath` to the data folder and run the script.

```
<basePath>/
└── test/
    ├── m1/
    │   ├── experiment_000.mat
    │   ├── experiment_000_bpod.mat
    │   ├── experiment_000_logAI.csv
    │   └── ...
    ├── m2/
    └── ... m6/
```

The script generates the panels of Figures 5 and 6 and Supplementary Figures 8b–d, 9, 10 and 11, each in its own window, and prints the statistics reported in their legends in the Command Window.

**Run time.** The first run processes every session and saves the aggregated data to `<basePath>/mfp_processed.mat`, which takes several hours. Later runs load this file and generate the figures in about a minute.

## Instructions for use

### Data format

Each recording session consists of three files in the mouse's folder:

| File | Contents |
|---|---|
| `experiment_###.mat` | Photometry signals: `sig` (470 nm) and `ref` (405 nm), samples × fibers, 20 Hz per channel. Fiber 1 is the dmPFC fiber (MD→dmPFC axons) and fiber 2 the MD fiber (MD cell bodies). |
| `experiment_###_bpod.mat` | Bpod `SessionData` recorded with `test.m`. |
| `experiment_###_logAI.csv` | Analog-input log of the photometry system. Column 1 is time (s) and column 7 the sync pulse sent by the Bpod at the start of each trial. |

### Settings

The settings at the top of `MFPanalysis.m` define the data to analyze:

| Setting | Default | Description |
|---|---|---|
| `basePath` | — | Data folder |
| `reprocess` | `false` | `true` rebuilds `mfp_processed.mat` from the raw data |
| `protocols` | `{'test'}` | Protocol folders to include |
| `mice` | `{'m1', ..., 'm6'}` | Mouse folders |
| `first_experiment_count`, `last_experiment_count` | `0`, `34` | Range of session numbers; missing sessions are skipped |

To analyze new data, arrange the files as above, adjust these settings and set `reprocess = true`.

### Analysis

`processDataForExperiment_zscored.m` aligns the Bpod and photometry clocks using the sync pulse, corrects each fiber's 470 nm signal with the 405 nm reference, z-scores it over the session, classifies trials from the lick times and extracts activity from 10 s before to 10 s after initial-cue onset. `MFPanalysis.m` pools the trials across sessions and mice and contains one section per figure:

| Script section | Panels |
|---|---|
| Figure 5 | Reaction times, activity by reaction time, and fast versus slow trials (5c–j) |
| Figure 6 | Effect sizes for the Figure 5i,j comparisons (6a), across reaction-time thresholds (6b) and across reaction-time windows in MD→dmPFC axons and MD cell bodies (6c); single-trial analyses of late intrinsic activity (6d–f) |
| Supplementary Figure 8 | Intrinsic preparatory versus pseudo-resting activity (S8b–d) |
| Supplementary Figure 9 | Fast versus slow trials across reaction-time thresholds (S9a–g) |
| Supplementary Figure 10 | Reaction-time windows in MD→dmPFC axons and MD cell bodies (S10a–i) |
| Supplementary Figure 11 | Successful and unsuccessful trials (S11a–c) |

After the data processing and shared definitions sections have run, each figure section can be run on its own; Figure 6a uses statistics computed in the Figure 5 section, so run that section before Figure 6. Figures 6b and 6c use the same comparisons as Supplementary Figures 9 and 10 but compute them within the Figure 6 section. Each section begins with its own settings, whose defaults reproduce the published panels. The procedures are described step by step in `manuscript_pseudocode_mouse.txt` and in the Methods of the paper.

## Behavioral protocols

Mice were trained with `train_one_tone.m` and then `train_two_tones.m`, and were tested and recorded with `test.m`.

- `train_one_tone.m` (go-cue training): each trial plays the go cue and delivers water at its onset, so mice learn to associate the go cue with water.
- `train_two_tones.m` (final training): an initial cue precedes the go cue, and licking during the initial cue ends the trial without water, so mice learn to wait for the go cue.
- `test.m` (test and recording sessions): the same trial structure as `train_two_tones.m`, but licking during the initial cue has no consequence; trials are classified offline.

In all three protocols, trials are separated by a variable inter-trial interval (11–21 s), and a sync pulse is sent to the photometry system at the start of each trial.

## Citation and availability

- **Paper:** Hedlund, M., Sadeghzadeh, S. et al. Intrinsic mental preparation as a distinct cognitive phenomenon associated with thalamoprefrontal circuit engagement across species.
- **Data:** Figshare, <https://doi.org/10.6084/m9.figshare.31945881>.
- **Code:** GitHub, <https://github.com/mhedlund17/RNET_Public_CCDT>; archived version on Zenodo, <https://doi.org/10.5281/zenodo.24483889>.
- **Correspondence:** vpbuch@stanford.edu.

## License

The Bpod protocols are adapted from the Operant example protocol of Bpod_Gen2 (Sanworks LLC; GNU General Public License v3).
