# math_ode_rk4

Numerical Ordinary Differential Equation (ODE) solvers written in pure Redblue.

## Features

- Fixed-step solvers: `step_euler`, `step_midpoint`, `step_rk4`, and `solve_fixed`
- Adaptive 5th-order Dormand-Prince solver: `step_rk45` and `solve_rk45` with error control and step-size adaptation
- Built-in coupled & scalar ODE systems: `exp_decay`, `logistic`, `harmonic`, `damped_harmonic`, `lotka_volterra`, `sir`, `van_der_pol`, `lorenz`, and general N-dimensional `linear_system` (`dy/dt = A*y + b`)
- Trajectory analysis: `trajectory_stats` (min, max, mean, final, range, L2 norm, total variation) and `sample_at_times`
