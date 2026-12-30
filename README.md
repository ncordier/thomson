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

The number of local minima grows exponentially with *n*. Both the dynamical simulation
and the optimizer therefore find low-energy local configurations, not guaranteed global
minima.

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
  v(t+dt) = tangent(v(t) + dt · F_tangential)
  ```

- deep-copying of the best configuration, checked after every step;
- uniform, historical cube, historical angle, and spiral initializers;
- optional random-state passing for reproducible initial placements.

The updated velocity is projected onto the new tangent plane by default. The original
integrator, which retains radial velocity components, remains available with
`--historical-integrator` or `step ~project_velocity:false`.

Coincident or zero-length positions are rejected with `Invalid_argument` rather than
silently receiving zero force. `energy` still returns `infinity` for a coincident pair
so invalid configurations can be measured and diagnosed.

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

The pure tests require only OCaml and `make`:

```sh
make test
```

Build the headless executable and run the OCaml smoke checks:

```sh
make build
make check
```

The graphical executable additionally requires OCaml's `graphics` library:

```sh
make graphics-build
make run N=20 STEPS=1000 INIT=uniform
make run N=20 STEPS=1000 INIT=spiral
```

`INIT` also accepts `cube` and `angles`. Extra command-line options can be passed with
`ARGS`, for example `make headless ARGS="--seed 42 --format json"`. `make clean` removes
generated OCaml artifacts.

## Command-line interface

The headless executable accepts the original positional arguments plus options:

```text
thomson-headless.exe [options] [n>=1] [steps>=0] [uniform|cube|angles|spiral]
```

| option | meaning | default |
|---|---|---|
| `--seed INT` | reproducible random seed; every run records its actual seed | random |
| `--headless` | suppress the graphics window in the graphical executable | false |
| `--format text\|json\|csv` | output format | `text` |
| `--method euler\|multistart` | dynamical simulation or line-search optimization | `euler` |
| `--restarts INT` | independent starts for `multistart` | `1` |
| `--coulomb-k FLOAT` | Coulomb constant | `0.1` |
| `--friction FLOAT` | linear friction | `0.1` |
| `--dt FLOAT` | Euler time step | `0.1` |
| `--historical-integrator` | retain radial velocity components | disabled |
| `--line-search-step FLOAT` | initial optimizer step | `0.1` |
| `--tolerance FLOAT` | optimizer tangent-gradient tolerance | `1e-8` |

Examples:

```sh
./thomson-headless.exe --seed 42 --format json 20 1000 uniform
./thomson-headless.exe --seed 42 --format csv --dt 0.05 --friction 0.2 20 1000 spiral
./thomson-headless.exe --seed 42 --method multistart --restarts 8 20 500 uniform
./thomson-headless.exe --seed 42 --historical-integrator 20 1000 uniform
```

JSON includes the run configuration, summary statistics, and every position and
velocity in the best configuration. CSV contains one row per best-configuration
particle, with the run summary repeated on each row. Non-finite JSON numbers are
represented by `null`; their CSV fields are empty.

For `multistart`, `initial_energy` and `final_energy` describe the restart that supplied
the returned best configuration.

## Multi-start line-search optimization

`optimizer.ml` provides a separate energy minimizer for numerical experiments. It
computes the analytic Coulomb-energy gradient, projects it onto each tangent plane,
and follows the negative gradient. A backtracking line search halves the step up to
40 times until the energy strictly decreases; accepted steps cautiously increase the
next trial step. Optimization stops at the iteration limit, the gradient tolerance,
or when no decreasing step can be found.

`Optimizer.multistart` derives independent random states from the supplied seed and
returns the best restart. This supplements rather than replaces the historical
fixed-step dynamical model. Multiple starts reduce sensitivity to initialization but
do not prove global optimality.

## Browser demo

Open [`index.html`](index.html) in a browser, keeping [`demo.js`](demo.js) beside it.
The demo provides the same forces, explicit Euler update order, tangent velocity
projection, three projections with depth coloring, and selectable initializers.

It displays current and best-so-far energy and can render the best configuration.
Energy produced during force calculation is reused for best-state tracking, with one
additional measurement per animation batch. **Reset** reuses the displayed seed;
**New seed** generates a different reproducible run. The cube and angle options are
intentionally labelled as non-uniform.

Run the JavaScript syntax and smoke tests with:

```sh
make test-js
```

## Regression tests

The 15 OCaml tests cover:

- analytic antipodal and regular-tetrahedron energies and distances;
- explicit Euler's use of old velocity and tangent velocity projection;
- compatibility of the historical integrator;
- deep copying and best-energy ordering;
- unit-position and tangent-velocity invariants;
- zero net force from action–reaction pairing;
- single-particle and collapsing-step behavior;
- invalid counts, steps, coincident particles, and restart counts;
- seeded initializer and multi-start reproducibility;
- convergence of the line-search optimizer to the tetrahedron energy.

The two Node smoke tests cover demo execution, pause/reset behavior, reproducible
seeds, new seeds, best-state readout, and best-configuration rendering.

## Project layout

| file | purpose |
|------|---------|
| `simulation.ml` | pure simulation core |
| `optimizer.ml` | gradient descent with backtracking line search and multi-start |
| `cli.ml` | argument parsing, execution, and text/JSON/CSV output |
| `main.ml` | headless executable entry point |
| `thomson.ml` | three-projection graphics and compatibility wrapper |
| `graphics_main.ml` | graphical executable entry point |
| `test_simulation.ml` | OCaml regression tests |
| `index.html` / `demo.js` | project page and browser demo |
| `test_demo.js` | browser smoke tests with a mocked DOM |
| `Makefile` | build, test, run, and clean targets |
| `archive/` | ignored local originals; not required for building or testing |

`Thomson.lancer n steps` remains available as a compatibility wrapper. Its optional
`seed` defaults to `0`, and its optional `project_velocity` defaults to `true`.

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
