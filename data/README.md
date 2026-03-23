# Data Directory

Place your allometric tree `.txt` files here before running `main_demo.m`.

Expected files:
- `tree_1.txt` — Red Pine (*Pinus resinosa*, PIRE)
- `tree_2.txt` — Red Maple (*Acer rubrum*, ACRU)

These files are not included in the repository due to their size.

## File format

Each `.txt` file encodes a tree as a list of cylinder segments.

```
(blank)
Tree properties :
height      <value>
radius      <value>
dbh         <value>
cdepth      <value>
cdepth      <value>

ID =          <int>
Parent id =   <int>
Next =        <int>        ← memory pointer, ignored
Prev =        <int>        ← memory pointer, ignored
Length =      <float>      [m]
Start Radius = <float>     [m]
End Radius =   <float>     [m]
Trop. factor = <float>
Trop. coeff =  <float>
Gamma =        <float>
Lamdacx =      <float>
Lamdacy =      <float>
Moisture =     <float>
Permittivity = <f1> <f2> <f3> <f4>
Phicx =        <float>
Phict =        <float>
Phix =         <float>
Phiy =         <float>
Start Location
x =  <float>
y =  <float>
z =  <float>
r =  <float>    ← polar, not used by converter
theta = <float>
phi =   <float>
Start Direction
x =  <float>
y =  <float>
z =  <float>
r =  <float>
theta = <float>
phi =   <float>
Trop. Direction
x =  <float>
y =  <float>
z =  <float>
r =  <float>
theta = <float>
phi =   <float>

(blank — separator before next cylinder block)
...
```

Each block is exactly **40 lines** (1 blank separator + 39 data lines).
