# allometric-tree-qsm

**Reading allometric tree cylinder files and converting them to TreeQSM-compatible `.mat` format and Modified version of QSM**

Allometry based tree generators produce text files that describe every branch segment as a 3-D cylinder.  This repository provides a MATLAB pipeline to:

1. **Read** the `.txt` cylinder files accurately
2. Generate [TreeQSM](https://github.com/InverseTampere/TreeQSM) and Modified QSM format `.mat` structure. 
3. **Visualise** trees with radius-proportional tapered line widths and colouring options and  **Batch-process** multiple tree files in one call

---

## Repository layout

```
allometric-tree-qsm/
├── main_demo.m          ← STEP 1: batch converter  (drop .txt → get .mat, no plot)
├── visualize_tree.m     ← STEP 2: on-demand viewer (set TREE_IDX, run to plot)
├── src/
│   ├── readAlloTree.m          main reader
│   ├── parseTreeHeader.m       header parser
│   ├── parseLineValue.m        "key = value" line helper
│   ├── parsePermittivity.m     4-value permittivity line helper
│   ├── alloTreeToQSM.m         raw struct → QSM struct (centres at origin)
│   ├── computeBranchOrder.m    BFS branch-order calculation
│   ├── plotAlloTree.m          3-D visualisation (tapered, wood palette)
│   └── batchConvertTrees.m     multi-file batch converter
├── utils/
│   └── create_mlx.m            convert main_demo.m to Live Script
├── data/
│   └── README.md               ← place .txt tree files here
└── output/                     ← .mat files appear here after running main_demo.m
```

---

## Workflow

### Step 1 — Convert (run once per batch of files)

1. Copy any number of allometric tree `.txt` files into `data/`
2. Run `main_demo.m`

The script reads every `.txt` in `data/`**.
A `<name>_qsm.mat` file is written to `output/` for each tree.  No plots are produced here. 

```
data/
  tree_1.txt    ← input
  tree_2.txt    ← input
  any_tree.txt  ← input
output/
  tree_1_qsm.mat    ← created
  tree_2_qsm.mat    ← created
  any_tree_qsm.mat  ← created
```

### Step 2 — Visualise 

1. Open `visualize_tree.m`
2. Set `TREE_IDX` to the number of the tree you want (the script lists them)
3. Optionally change `COLOR_BY` and `FAST_MODE`
4. Run

```matlab
TREE_IDX  = 1;        % pick which tree
COLOR_BY  = 'wood';   % 'wood' | 'branchorder' | 'radius' | 'moisture' | 'uniform'
FAST_MODE = false;    % true for quick preview of large trees
```

---

## Coordinate system

The `.txt` files use a **right-handed Cartesian system with Z pointing vertically upward**:

- **Z** = height above ground [m]
- **X, Y** = horizontal position in the forest scene [m]

The large X, Y offsets (e.g. trunk base at X=48, Y=-60 for tree_1) place the tree within
a wider terrain or forest plot coordinate system, not at the origin.  All geometry
(start points, direction vectors) is in metres.

---

## Cylinder file parameter definitions

Each cylinder block stores geometry and microwave-scattering parameters.

### Geometry

| Parameter | Symbol | Description |
|---|---|---|
| `Length` | *l* | Total length of the cylinder [m] |
| `Start Radius` | *r_s* | Radius at the start (base) of the cylinder [m] |
| `End Radius` | *r_e* | Radius at the tip of the cylinder [m] |
| `Start Location` (x,y,z) | **b₀** | 3-D Cartesian start point [m] |
| `Start Direction` (x,y,z) | **ẑ₀** | Unit direction vector (axis) of the cylinder |

The cylinder is a **tapered frustum (truncated cone)** defined by *r_s* at one end and *r_e*
at the other.  This taper is what makes the STL rendering look tapered.  In this repo,
`qsm.cylinder.start_radius` and `qsm.cylinder.end_radius` both preserve the taper.
`qsm.cylinder.radius` is their mean.

#### Why are some radii negative?

Some terminal branches store negative `Start Radius` / `End Radius` values (e.g. −0.00877 m).
Our guess is this is a **sign artefact** in the C-code tree generator, not a physical negative radius.
The correct value is the absolute value.  `readAlloTree` applies `abs()`.

### Tropism (need to verify)

| Parameter | Symbol | Description |
|---|---|---|
| `Trop. factor` | *d_p* | Tropism factor: how strongly the branch is pulled toward the tropism direction.  0 = no pull, 1 = full alignment.  Trunk = 0.1 (slight upward pull); branches = 0.4 (stronger pull toward light/gravity). |
| `Trop. coeff` | — | Derived from *d_p* as `d_p / (2√(1−d_p²))`.  This sigmoid transform is used in the actual curvature equations.  See `branch.m: assign_branch`. |
| `Trop. Direction` (x,y,z) | **p** | The direction the branch is attracted toward.  For the trunk: [0,0,1] (straight up, gravitropism).  For branches: often [0.5, 0.5, 0.707] (upward + lateral, phototropism). |

### Curvature (need to verify)

The generator adds realistic curvature along each branch using a sinusoidal model.

| Parameter | Symbol | Description |
|---|---|---|
| `Gamma` | γ | Curvature scaling factor: overall magnitude of the branch curve |
| `Lamdacx` | λ_cx | Curvature wavelength in the local x-direction [normalised units] |
| `Lamdacy` | λ_cy | Curvature wavelength in the local y-direction |
| `Phicx` | φ_cx | Random phase angle for curvature in local x |
| `Phict` | φ_ct | Random phase angle for curvature (transverse, labelled "Phicy" in `branch.m`) |
| `Phix` | φ_x | Random phase angle for the x-component of the axis deviation |
| `Phiy` | φ_y | Random phase angle for the y-component of the axis deviation |

The Phi values randomise the curvature so every branch looks slightly different even with the same Gamma and Lambda settings.

### Electromagnetic properties

These parameters are used for microwave backscatter modelling (Layer 2 scope).

| Parameter | Symbol | Description |
|---|---|---|
| `Moisture` | — | Fractional volumetric moisture content of the wood (0 = bone-dry, 1 = fully saturated).  Directly drives the dielectric permittivity via a mixing model. |
| `Permittivity` (4 values) | ε | Effective dielectric permittivity of the branch material, stored as two complex numbers for two polarisations: **[Re(ε_HH), Im(ε_HH), Re(ε_VV), Im(ε_VV)]**.  HH = horizontal-horizontal, VV = vertical-vertical (radar/SAR polarisation convention).  Higher moisture → higher Im(ε) → stronger absorption. |


---

## Tree-level header fields

| Field | Description |
|---|---|
| `height` | Total tree height, ground to tip [m] |
| `crown_radius` | Maximum horizontal crown extent (canopy radius) [m] |
| `dbh` | Diameter at breast height (1.3 m above ground) [m].  Note: this is the *diameter*, so `dbh/2` = trunk radius.  Matches `max(start_radius)` of the trunk cylinder. |
| `cdepth1` | **Live crown depth**: vertical length of the foliage-bearing portion of the crown [m].  For tree_1: 18.77 m out of 30 m total height. |
| `cdepth2` | **Secondary canopy metric** from the generator: likely the crown *stub length* or a sub-canopy structural parameter used in the EM scattering model.  Its exact physical meaning depends on the generator documentation. |

---

## QSM output format

`qsm.cylinder` fields (N = number of cylinders):

| Field | Size | Description |
|---|---|---|
| `radius` | N×1 | Mean cylinder radius [m] |
| `start_radius` | N×1 | Start radius [m] (taper base) |
| `end_radius` | N×1 | End radius [m] (taper tip) |
| `length` | N×1 | Cylinder length [m] |
| `start` | N×3 | Start point [x y z] [m] |
| `axis` | N×3 | Unit direction vector [x y z] |
| `end` | N×3 | End point [x y z] [m] |
| `parent` | N×1 | 1-based parent **index** (0 = root) |
| `id` | N×1 | Original ID from file |
| `BranchOrder` | N×1 | Graph depth from root (0 = trunk base) |
| `moisture` | N×1 | Fractional moisture content |
| `permittivity` | N×4 | Dielectric permittivity [Re_HH Im_HH Re_VV Im_VV] |
| `trop_dir` | N×3 | Tropism direction [x y z] |

`qsm.treedata` fields: `height`, `crown_radius`, `dbh`, `cdepth1`, `cdepth2`, `num_cylinders`

---



## `plotAlloTree` colour options

| `ColorBy` | Description |
|---|---|
| `'wood'` | Dark bark on trunk, light tan on twigs — matches STL appearance **(default)** |
| `'branchorder'` | Parula colourmap; higher branch order = yellow/bright |
| `'radius'` | Copper colourmap; thicker = warm |
| `'moisture'` | Cool colourmap; wetter wood = cyan |
| `'uniform'` | Single forest-green |

---

## Requirements

- MATLAB R2016b or later (`inputParser`, `ismember`, `tiledlayout` in demo)
- `tiledlayout` requires R2019b; replace with `subplot` for older versions
- No additional toolboxes required

---

## Tested tree species

| File | Species | Common name | Cylinders |
|---|---|---|---|
| `tree_1.txt` | *Pinus resinosa* (PIRE) | Red Pine | 2 646 |
| `tree_2.txt` | *Acer rubrum* (ACRU) | Red Maple | 9 701 |

---

## Citation / acknowledgements

Tree files generated with a physics-based allometric tree simulator.
QSM format inspired by [Raumonen et al. (2013)](https://doi.org/10.3390/rs5020491).
