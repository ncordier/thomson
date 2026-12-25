# TIPE 2006 — Uniform distribution of points on a sphere

*« Répartition uniforme de points sur une sphère »* — a 2005–2006 TIPE (French CPGE
personal project) by **Nicolas Cordier**: a numerical study of the **Thomson problem**
written in **OCaml** (originally Caml Light).

## The problem

Distribute *n* points on a sphere as uniformly as possible. The project defines
"uniform" physically: place *n* equally charged particles on the unit sphere and seek
a configuration of minimum potential energy:

```
Ep = Σ 1 / |xᵢ − xⱼ|      over all pairs i < j     (Riesz s-energy, s = 1)
```

The number of local minima grows exponentially with *n*, so the initial placement
matters and the energy is not guaranteed to decrease monotonically.

## Simulation core

`simulation.ml` is a pure OCaml module with no graphics or toplevel dependencies.
It provides:

- pair energy and minimum-distance calculations;
- repulsive Coulomb forces with action–reaction pairing (`k = 0.1`);
- linear friction (`cf = 0.1`) and removal of the normal force component;
- explicit Euler integration (`dt = 0.1`):

  ```text
  F = F(old positions, old velocities)
  p(t+dt) = normalize(p(t) + dt · v(t))
  v(t+dt) = v(t) + dt · F_tangential
  ```

- deep-copying of the best configuration, checked after every step;
- uniform, historical cube, historical angle, and spiral initializers.

The displayed `Ep` is the dimensionless Riesz energy. The force constant `k` scales
the dynamics and is not included in that displayed energy.

### Initializers

- `random_uniform`: sample `z` uniformly on `[-1, 1]` and the azimuth uniformly;
  this gives a uniform distribution on the sphere.
- `random_cube`: normalize a random cube point; retained as a deliberately
  non-uniform historical comparison.
- `random_angles`: sample `theta` and `phi` uniformly; retained as a deliberately
  non-uniform historical comparison because it clusters points near the poles.
- `spiral`: the Hardin–Saff-style spiral with `hw = 3.6`, including the `n = 1` case.

## Build and test

The pure tests do not require the graphics library:

```sh
make test
```

The graphical executable requires OCaml's `graphics` library:

```sh
make run N=20 STEPS=1000 INIT=uniform
make run N=20 STEPS=1000 INIT=spiral
```

`INIT` also accepts `cube` and `angles`. The executable validates that `n >= 1`
and `steps >= 0`. `Thomson.lancer n steps` remains available as a compatibility
wrapper around the driver. `make clean` removes generated OCaml artifacts.

The regression tests in `test_simulation.ml` cover:

- the analytic antipodal energy `0.5` and distance `2`;
- the regular tetrahedron's distance and energy;
- explicit Euler's use of the old velocity for the position update;
- deep copying of the saved best state;
- single-particle spiral initialization and invalid particle counts.

## Browser demo

Open [`index.html`](index.html) in a browser. It provides the same force model and
explicit Euler update order as the OCaml core, three projections with depth coloring,
a live energy/minimum-distance readout, and selectable initializers. The cube and
angle options are intentionally labelled as non-uniform.

## Project layout

| file | purpose |
|------|---------|
| `simulation.ml` | pure simulation core |
| `thomson.ml` | three-projection graphics and driver |
| `main.ml` | command-line argument handling |
| `test_simulation.ml` | regression tests |
| `Makefile` | test, graphical build, and clean targets |
| `index.html` | project page and browser demo |
| `archive/` | ignored local originals; not required for building or testing |

## Historical results

The original report reported, among other configurations:

| n | structure | Ep |
|---|-----------|----|
| 2 | two antipodal points | 0.5 |
| 4 | regular tetrahedron | 3.6742346 |
| 8 | square antiprism | — |
| 20 | dodecahedral arrangement | 150.8815683 |

These are historical report values, not a claim that this repository re-verified
every large-`n` run. The analytic `n = 2` and `n = 4` cases are covered by tests.

## References

- D. P. Hardin & E. B. Saff, *Discretizing Manifolds via Minimum Energy Points*, Notices of the AMS, 2004
- E. B. Saff & A. B. J. Kuijlaars, *Distributing Many Points on a Sphere*, Math. Intelligencer, 1997
- J. R. Morris, D. M. Deaven & K. M. Ho, *Genetic-algorithm energy minimization for point charges on a sphere*, Phys. Rev. B 53, 1996
- E. L. Altschuler & A. Pérez-Garrido, *New Global Minima for Thomson's Problem*, 2004
