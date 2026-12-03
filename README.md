# TIPE 2006 — Uniform distribution of points on a sphere

*« Répartition uniforme de points sur une sphère »* — a 2005–2006 TIPE (French CPGE
personal project) by **Nicolas Cordier**: a numerical study of the **Thomson problem**
written in **OCaml** (originally Caml Light).

## The problem

Distribute *n* points on a sphere as uniformly as possible. The project defines
"uniform" physically: place *n* equally charged particles on the unit sphere and keep
the configuration of **minimum potential energy**:

```
Ep = Σ 1 / |xᵢ − xⱼ|      over all pairs i < j     (Riesz s-energy, s = 1)
```

The number of local minima grows exponentially with *n*, so the initial placement
matters and the energy is not monotonically decreasing.

## The simulation

Each particle has a position and a velocity on the unit sphere. Every time step:

- repulsive **Coulomb force** `k / r²` from every other particle (k = 0.1)
- linear **fluid friction** `−cf · v` (cf = 0.1) to drain kinetic energy
- the **normal component of the net force is cancelled** (dot product), keeping the motion tangential
- **explicit Euler** integration: `p += dt·v`, `v += dt·F` (dt = 0.1), then re-projection onto the sphere

Initial placements compared: random cube projection (bad: corners), random angles
(bad: clumping at the poles), normal-deviate, trigonometric, and a **spiral** placement
(hw = 3.6, after Hardin & Saff).

## Results (matching published values)

| n | structure found | Ep |
|---|-----------------|----|
| 2 | two antipodal points (distance 2) | 0.5 |
| 4 | regular tetrahedron (all 6 distances = 1.632993…) | 3.6742346 |
| 8 | square antiprism | — |
| 20 | dodecahedral arrangement | 150.8815683 (theory: 150.8815683) |

The report also covers the Platonic solids, dual polyhedra (cube↔octahedron,
dodecahedron↔icosahedron), Euler's formula (a hexagon/pentagon tiling of the sphere
has exactly 12 pentagons — the football / C₆₀ fullerene), and applications (golf-ball
dimples, virus capsids, satellites, radar testing, …).

## Try it live

Open [`index.html`](index.html) in any browser: a standalone page about the project with
a **live JavaScript port** of the simulation — same forces, same Euler scheme, and the
original's three projections (x–y, y–z, x–z) with depth coloring. Slider for *n*,
random/spiral initialisation, live energy readout.

## Repository layout

| file | what it is |
|------|------------|
| `thomson.ml` | the **OCaml** simulation — the single source kept; `lancer nombre tentatives` runs any n (e.g. `lancer 20 1000`). The original 2006 versions were removed and are intentionally not kept in this repository |
| `redaction-tipe.md` | the 2006 written report, converted to Markdown: model, results, geometry, bibliography (figures omitted) |
| `README.md` | this file |
| `index.html` | project webpage + live demo (this README's companion) |

### Running the OCaml code

`thomson.ml` is written for the interactive toplevel (it starts with `#load`/`#use`
directives and uses the `Graphics` library):

```
ocaml graphics.cma
# #use "thomson.ml" ;;
# lancer 20 1000 ;;
```

## Changes made with AI assistance

This repository was reworked with AI assistance; the **original 2006 code is intentionally
not kept in the repository** (git history was squashed to a single commit), so the changes
are listed here instead:

- **Consolidation to one OCaml source**: the three original files (`caml 38.ml` in Caml
  Light, `ocaml 38.ml`, `ocaml 38 bis avec nombre.ml`) were reduced to a single file,
  `thomson.ml` — the parameterized OCaml version (`lancer nombre tentatives`), renamed to
  remove spaces from the filename.
- **Bug fixes in `thomson.ml`** (each verified by re-running a line-by-line port of the
  code; it still converges to the published minima, n = 20 → 150.8815683):
  - `verifier` now deep-copies the best configuration — it previously stored array
    references, so the "saved" state kept mutating with the live system;
  - `afficher_meilleur` now draws the saved configuration (it drew the live system while
    printing the saved one);
  - `action_sur_le_systeme` now implements the documented Euler scheme `p += dt·v`,
    `v += dt·F` — the stored velocity was previously scaled in place by `dt`;
  - `placerspirale` is guarded for `n < 2` (previously a silent NaN from a division by
    `nombre - 1`);
  - depth colors are clamped to `Graphics.rgb`'s 0–255 range.
- **Report**: `rédaction tipe.doc` was converted to `redaction-tipe.md` (text kept,
  figures omitted).
- **Added**: `index.html` (project page with a live JavaScript port of the simulation)
  and this `README.md`.

## References

- D. P. Hardin & E. B. Saff, *Discretizing Manifolds via Minimum Energy Points*, Notices of the AMS, 2004
- E. B. Saff & A. B. J. Kuijlaars, *Distributing Many Points on a Sphere*, Math. Intelligencer, 1997
- J. R. Morris, D. M. Deaven & K. M. Ho, *Genetic-algorithm energy minimization for point charges on a sphere*, Phys. Rev. B 53, 1996
- E. L. Altschuler & A. Pérez-Garrido, *New Global Minima for Thomson's Problem*, 2004

(see the bibliography in `redaction-tipe.md` for the full list)
