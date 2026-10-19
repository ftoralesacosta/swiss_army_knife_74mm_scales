// =============================================================================
//  74mm Victorinox Titanium Liner + Pocket Clip - 1 mm 3D MODEL
// =============================================================================
//  FDM fit-check model (print it, test the bit + clip feel), built from the
//  exact same 2D flat pattern as the laser-cut part (laser_cut_ready.svg).
//    model = "free"      : formed shape as it should look OFF the knife (after
//                          springback) - the flat pad sits parallel to the scale
//                          but preload_mm BELOW its top (into the ghost scale)
//    model = "installed" : on the knife - ramp flexed so the pad sits on the scale
//    model = "flat"      : the laser-cut blank, 1 mm thick
//
//  Formed tab profile (side view), starting at the bend:
//     ___
//    |   \                                  <- 1. tight 180 + taper, just tall enough for the bit
//    |    \______________/                  <- 2. long ramp aimed below the scale (the spring)
//    |_____________________________           3. leveling bend -> FLAT PAD parallel to the scale,
//                                                sandwiched flat-on-flat (won't mark the scale)
//                                             4. flare bend -> tip lifts flare_rise for pockets
//
//  Cut geometry, bit cutout ("slot"/"hex") & the main bend live in
//  liner_flat_pattern.scad; the forming-only parameters below do NOT change
//  the laser pattern.
//  STL export:
//    /Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD -o ../74mm_Ti_Liner_Clip.stl liner_3d.scad
//  e.g. hex version:  ... -D 'bit_cutout="hex"' liner_3d.scad
// =============================================================================

_liner_lib = true;               // stops liner_flat_pattern.scad from rendering its 2D output
include <liner_flat_pattern.scad>

/* [3D Model] */
model      = "free";             // "free", "installed" or "flat"
show_scale = true;               // ghost of the 74mm scale sitting on the liner
show_bit   = true;              // ghost 4 mm hex bit in the nose
bit_length = 28;

/* [Clip Form] */
scale_thick = 2.0;               // Scale thickness (target_thick in the scale file)
preload_mm  = 1.5;               // Free state: flat pad sits this far BELOW the scale top (tension)
pad_len     = 8.0;               // Flat pad length (>= 4 mm)
level_r     = 3.0;               // Inner radius of the leveling bend (ramp -> parallel to scale)
flare_len   = 8.0;               // Flat length of the flared tip section (from the tip back)
flare_rise  = 1.5;               // Tip lift above the pad's contact face, 1 - 2 mm
flare_r     = 5.0;               // Inner radius of the flare bend
// The ramp takes up whatever tab length is left; its angle is solved so the pad
// lands exactly at the target height.
// Free-state pad tilt (far end DOWN toward the tip) so the pad is perfectly flat
// and flush once the scale pushes it up preload_mm. undef = calculated from beam
// theory (below); or set a number in degrees to override.
pad_tilt_override = undef;

/* [Finish] */
edge_r     = 0.35;               // Rounding on the clip's edges (both faces, incl. the bit cutout)
edge_steps = 4;                  // Layers per rounded edge
arc_step   = 5;                  // Degrees per strip when wrapping the pattern around a bend

big = 500;
K = bend_k_factor;
t = sheet_t;
bend_start_y = tab_root_y - bend_start;             // Y where the 180 bend begins
bend_axis_z  = t + bend_inner_r;                    // 180 bend axis height (parallel to X)

// ----------------------------------------------------------------------------
//  Path kinematics (side view). State [y, z, theta]: a point on the sheet's
//  original BOTTOM face, tangent (cos theta, sin theta), normal toward the
//  original top face n = (sin theta, -cos theta). Starts heading -Y.
//  ["A", side, inner_r, angle]: side +1 curls toward the original top face,
//  -1 toward the bottom face. ["L", length]: straight.
// ----------------------------------------------------------------------------
function seg_flat(seg) = seg[0] == "L" ? seg[1] : PI * abs(seg[3]) / 180 * (seg[2] + K * t);
function rot2(v, a) = [v[0] * cos(a) - v[1] * sin(a), v[0] * sin(a) + v[1] * cos(a)];
function step(st, seg) =
    seg[0] == "L" ? [st[0] + seg[1] * cos(st[2]), st[1] + seg[1] * sin(st[2]), st[2]]
    : let(sd = seg[1], R = sd > 0 ? seg[2] + t : -seg[2],
          n = [sin(st[2]), -cos(st[2])],
          C = [st[0] + n[0] * R, st[1] + n[1] * R],
          p = rot2([st[0] - C[0], st[1] - C[1]], -sd * seg[3]))
      [C[0] + p[0], C[1] + p[1], st[2] - sd * seg[3]];
function pose(segs, k, i = 0, st = [0, 0, 180]) = i >= k ? st : pose(segs, k, i + 1, step(st, segs[i]));
function contact_z(st) = st[1] + t * (-cos(st[2]));  // Original top face (faces the scale after the 180)

// ----------------------------------------------------------------------------
//  Solve the clip form
// ----------------------------------------------------------------------------
function flare_arc(a) = PI * a / 180 * (flare_r + K * t);
function flare_rise_at(a) = (flare_r + t) * (1 - cos(a)) + (flare_len - flare_arc(a)) * sin(a);
function solve_flare(lo = 0, hi = 60, n = 40) =
    n == 0 ? (lo + hi) / 2
           : let(m = (lo + hi) / 2) flare_rise_at(m) < flare_rise ? solve_flare(m, hi, n - 1)
                                                                  : solve_flare(lo, m, n - 1);
flare_angle = solve_flare();

// Flat length left for [180+a arc] + ramp + [leveling arc]
head_total = tab_length - bend_start - pad_len - flare_len;
function arc_flat(r, a) = PI * abs(a) / 180 * (r + K * t);
function ramp_len(a, tilt) = head_total - arc_flat(bend_inner_r, 180 + a) - arc_flat(level_r, a - tilt);

// a = taper past 180 (ramp descent angle); tilt = pad left tilted down by this much
function tab_segments(a, tilt = 0) = [
    ["A", +1, bend_inner_r, 180 + a],
    ["L", ramp_len(a, tilt)],
    ["A", -1, level_r, a - tilt],
    ["L", pad_len],
    ["A", -1, flare_r, flare_angle],
    ["L", flare_len - flare_arc(flare_angle) + 1]   // +1: runs past the tip (empty pattern)
];
function load_segments(a, tilt) = concat([for (i = [0 : 2]) tab_segments(a, tilt)[i]], [["L", pad_len / 2]]);
function pad_center_z(a, tilt) = contact_z(pose(load_segments(a, tilt), 4));

// Taper so the pad CENTER's contact face lands at z_target
function solve_taper(z_target, tilt, lo = 0, hi = 45, n = 40) =
    n == 0 ? (lo + hi) / 2
           : let(m = (lo + hi) / 2) pad_center_z(m, tilt) > z_target ? solve_taper(z_target, tilt, m, hi, n - 1)
                                                                     : solve_taper(z_target, tilt, lo, m, n - 1);

// ---- Pad tilt from beam theory --------------------------------------------
// Installing the scale pushes the pad center up by preload_mm with a vertical
// contact force F (flush pad => resultant at the pad center). The clip is a
// curved cantilever from the bend start (the liner is held flat by the scale)
// through the U, ramp and leveling bend. With M(s) = F * (yL - y(s)):
//   rotation at load  theta = INT M / EI ds
//   lift at load      delta = INT M (yL - y) / EI ds      (unit-load method)
//   => theta = delta * INT (yL-y)/w ds / INT (yL-y)^2/w ds
// E and t cancel; I is proportional to the local width w (the bit cutout
// narrows the U). Small-deflection, linear-elastic.
function sub_seg(seg, f) = seg[0] == "L" ? ["L", seg[1] * f] : ["A", seg[1], seg[2], seg[3] * f];
function flat_upto(segs, i) = i <= 0 ? 0 : flat_upto(segs, i - 1) + seg_flat(segs[i - 1]);
function mid_y(st) = st[0] + t / 2 * sin(st[2]);    // Mid-plane of the sheet
function cut_w(s_root) =
    let(d = abs(s_root - cutout_center_from_root))
    d > cutout_half_len ? 0
    : bit_cutout == "hex" ? let(h = bend_inner_r * sin(min(90, d / bend_r_neutral * 180 / PI)))
                            max(0, 2 * (hex_R - h / sqrt(3)))
    : slot_width;
function beam_samples(segs, n = 30) = [
    for (i = [0 : len(segs) - 1])
        let(st0 = pose(segs, i), L = seg_flat(segs[i]), s0 = flat_upto(segs, i))
        for (k = [0 : n - 1])
            let(f = (k + 0.5) / n, st = step(st0, sub_seg(segs[i], f)))
            [mid_y(st), tab_width - cut_w(bend_start + s0 + f * L), L / n]];
function sum(v, i = 0, acc = 0) = i >= len(v) ? acc : sum(v, i + 1, acc + v[i]);
function tilt_for(a, tilt) =
    let(segs = load_segments(a, tilt), yL = mid_y(pose(segs, len(segs))), sm = beam_samples(segs),
        num = sum([for (q = sm) (yL - q[0]) / q[1] * q[2]]),
        den = sum([for (q = sm) pow(yL - q[0], 2) / q[1] * q[2]]))
    preload_mm * num / den * 180 / PI;

z_free = t + scale_thick - preload_mm;              // Free: pad center preload_mm below the scale top
z_inst = t + scale_thick;                           // Installed: on the scale
// Taper and tilt depend on each other - fixed-point iterate
function iterate_tilt(k, tilt) = let(tl = tilt_for(solve_taper(z_free, tilt), tilt))
    k == 0 ? tl : iterate_tilt(k - 1, tl);
pad_tilt   = is_undef(pad_tilt_override) ? iterate_tilt(6, 0) : pad_tilt_override;
taper_free = solve_taper(z_free, pad_tilt);
taper_installed = solve_taper(z_inst, 0);           // Illustrative: pad flat on the scale

assert(pad_len >= 4, "pad_len must be at least 4 mm");
assert(ramp_len(taper_free, pad_tilt) > 0, "Clip form: no room for the ramp - shorten pad_len / flare_len");
assert(flare_arc(flare_angle) < flare_len, "flare_r too large for flare_len / flare_rise");

_pad_free = pose(load_segments(taper_free, pad_tilt), 4);
echo(str("Clip form (free): 180 bend formed to ", 180 + taper_free, " deg, ramp ", ramp_len(taper_free, pad_tilt),
         " mm at ", taper_free, " deg, leveling bend ", taper_free - pad_tilt, " deg"));
echo(str("PAD TILT (free state): ", pad_tilt, " deg, far end DOWN toward the tip -> flat & flush when pushed up ",
         preload_mm, " mm. Pad center ", bend_start_y + _pad_free[0] - tab_root_y,
         " mm in from the scale tip, contact face at Z=", contact_z(_pad_free), " (scale top ", z_inst, ")"));

// ---- Clip opening capacity ------------------------------------------------
// Same beam model: F per mm of lift = E / INT (yL-y)^2 / I ds, and bending
// stress 6 M / (w t^2) peaks where the lever (yL - y) is largest and the
// section narrowest - the nose of the U, beside the bit cutout.
mat_E           = 114000;   // MPa  (Ti-6Al-4V; ~3500 for PLA, ~2100 for PETG)
mat_yield       = 830;      // MPa  (Ti-6Al-4V annealed sheet min.; ~50 PLA, ~45 PETG)
mat_fatigue     = 400;      // MPa  "use every day" stress limit (laser-cut edges, ~1/2 yield)
function clip_capacity(a, tilt) =
    let(segs = load_segments(a, tilt), yL = mid_y(pose(segs, len(segs))), sm = beam_samples(segs, 60),
        C    = sum([for (q = sm) pow(yL - q[0], 2) / (q[1] * pow(t, 3) / 12) * q[2]]),
        kF   = mat_E / C,                                               // N per mm of lift
        smax = kF * max([for (q = sm) 6 * (yL - q[0]) / (q[1] * t * t)]), // MPa per mm of lift
        rot  = tilt_for(a, tilt) / preload_mm)                          // deg of pad rotation per mm
    [kF, smax, rot];
_cap = clip_capacity(taper_free, pad_tilt);
function _open(sig) = let(lift = sig / _cap[1]) [lift - preload_mm, (lift - preload_mm) * _cap[2]];
echo(str("CLIP: spring rate ", _cap[0], " N/mm, contact force on the scale ", _cap[0] * preload_mm,
         " N, peak stress at the nose ", _cap[1] * preload_mm, " MPa when installed"));
echo(str("CLIP OPENING past flush - daily use (", mat_fatigue, " MPa): ", _open(mat_fatigue)[0], " mm at the pad = ",
         _open(mat_fatigue)[1], " deg;  permanent set (", mat_yield, " MPa): ", _open(mat_yield)[0], " mm = ",
         _open(mat_yield)[1], " deg"));

// ----------------------------------------------------------------------------
//  Geometry
// ----------------------------------------------------------------------------
module window_2d(y_min, y_max) { translate([-big / 2, y_min]) square([big, y_max - y_min]); }

// Rounded-edge slab layers: [z0, z1, inset]
function edge_inset(d) = d >= edge_r ? 0 : edge_r - sqrt(edge_r * edge_r - pow(edge_r - d, 2));
function slab_layers(m) = concat(
    [for (k = [0 : edge_steps - 1]) let(z0 = k * edge_r / edge_steps, z1 = (k + 1) * edge_r / edge_steps)
        [k == 0 ? -m : z0, z1, edge_inset((z0 + z1) / 2)]],
    [[edge_r, t - edge_r, 0]],
    [for (k = [edge_steps - 1 : -1 : 0]) let(z0 = t - (k + 1) * edge_r / edge_steps, z1 = t - k * edge_r / edge_steps)
        [z0, k == 0 ? t + m : z1, edge_inset((z0 + z1) / 2)]]);

// Tab between flat distances s_from..s_to (from the bend start), recentred so
// s_center sits at y = 0 and running toward -Y, with rounded edges.
// fy stretches along the tab (arcs), m extends the top/bottom layers (arcs).
module tab_slab(s_from, s_to, s_center, fy = 1, m = 0) {
    for (L = slab_layers(m))
        translate([0, 0, L[0]]) linear_extrude(height = L[1] - L[0])
            scale([1, fy]) translate([0, -(bend_start_y - s_center)])
                intersection() {
                    window_2d(bend_start_y - s_to, bend_start_y - s_from);
                    if (L[2] > 0) offset(r = -L[2]) tab_cut_2d(); else tab_cut_2d();
                }
}

// Walks the segment list. Local frame at each segment start: sheet runs toward
// -Y, occupies Z = 0..t. Arcs are built from thin strips of the real pattern
// (cutout included), each laid tangent and trimmed to its exact sector.
module formed_path(segs, i = 0, s0 = 0) {
    if (i < len(segs)) {
        seg = segs[i];
        if (seg[0] == "L") {
            L = seg[1];
            tab_slab(s0, s0 + L, s0);
            translate([0, -L, 0]) formed_path(segs, i + 1, s0 + L);
        } else {
            side = seg[1]; r = seg[2]; a = seg[3];
            arc = seg_flat(seg);
            n   = max(1, ceil(abs(a) / arc_step));
            da  = a / n;  ds = arc / n;
            cz  = side > 0 ? r + t : -r;                 // Bend axis height (local)
            c0  = side > 0 ? -90 : 90;                   // Direction axis -> sheet
            f   = 1.05 * (r + t + 0.1) / (r + K * t);    // Stretch strip to cover the outer arc
            for (j = [0 : n - 1]) {
                s_mid = s0 + (j + 0.5) * ds;
                translate([0, 0, cz]) rotate([-side * (j + 0.5) * da, 0, 0]) translate([0, 0, -cz])
                intersection() {
                    tab_slab(s_mid - ds / 2, s_mid + ds / 2, s_mid, f, 0.1);
                    rotate([90, 0, 90]) linear_extrude(height = 2 * tab_width, center = true)
                        translate([0, cz])
                        polygon(concat(
                            [for (k = [0 : 4]) let(q = c0 - da / 2 + k * da / 4) (r + t) * [cos(q), sin(q)]],
                            [for (k = [4 : -1 : 0]) let(q = c0 - da / 2 + k * da / 4) r * [cos(q), sin(q)]]));
                }
            }
            translate([0, 0, cz]) rotate([-side * a, 0, 0]) translate([0, 0, -cz])
                formed_path(segs, i + 1, s0 + arc);
        }
    }
}

module liner_formed_3d(taper, tilt) {
    // Liner body (sharp edges - it's sandwiched in the knife)
    linear_extrude(height = t) intersection() { liner_flat_pattern(); window_2d(tab_root_y, big); }
    // Short flat stretch of tab between the scale tip and the bend (rounded edges)
    translate([0, bend_start_y, 0]) tab_slab(-bend_start, 0, 0);
    // Everything after the bend start
    translate([0, bend_start_y, 0]) formed_path(tab_segments(taper, tilt));
}

color("SlateGray")
    if (model == "flat")           linear_extrude(height = t) liner_flat_pattern();
    else if (model == "installed") liner_formed_3d(taper_installed, 0);
    else                           liner_formed_3d(taper_free, pad_tilt);

if (show_scale)
    %translate([0, 0, t]) scale_3d();

// Hex bit butted against the scale end, on the nose axis, sticking out like a
// pen tip. Slot mode: flats face the slot walls (+/-X). Hex mode: flats face the legs.
if (show_bit && model != "flat")
    %translate([0, tab_root_y, bend_axis_z])
        rotate([90, 0, 0])
            linear_extrude(height = bit_length)
                rotate(bit_cutout == "hex" ? 0 : 30) circle(d = 4.0 / cos(30), $fn = 6);
