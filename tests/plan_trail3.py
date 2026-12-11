#!/usr/bin/env python3
"""v1.0.0 Update 3 W1 — plan the summit trail on SMOOTHED heights.

The baked mountain is knife-edge ridged (620 m clamp spikes, 80 deg
faces at 25 m scale), so routing on raw heights produces a 25 m-scale
wiggle path with 134 m cuts.  The generator will smooth a band around
the trail (blurred heights), so the route is planned on a Gaussian-
blurred grid (sigma 50 m) — the shape the trail corridor will actually
have.  Same Dijkstra (steep-step penalty) + RDP, but RDP tolerance
60 m for clean long switchback legs.  Cut/fill is reported vs the
ORIGINAL grid (the surgery the blur band + carve must absorb).
"""
import csv, heapq, math, bisect
import numpy as np
from scipy.ndimage import gaussian_filter

XS, ZS = [], []
with open("tests/probe_u3_grid.csv") as f:
    r = csv.reader(f)
    header = next(r)
    XS = [int(v) for v in header[1:]]
    rows = []
    for row in r:
        ZS.append(int(row[0]))
        rows.append([float(v) for v in row[1:]])
H = np.array(rows)          # rows: z, cols: x
Hs = gaussian_filter(H, sigma=2.0)   # 2 px * 25 m = 50 m sigma
grid = {(x, z): H[j][i] for j, z in enumerate(ZS) for i, x in enumerate(XS)}
sgrid = {(x, z): Hs[j][i] for j, z in enumerate(ZS) for i, x in enumerate(XS)}

START = (500, -1450)
GOAL = (500, -3400)
STEP = 25

def neighbors(p):
    x, z = p
    for dx, dz in ((STEP,0),(-STEP,0),(0,STEP),(0,-STEP),
                   (STEP,STEP),(STEP,-STEP),(-STEP,STEP),(-STEP,-STEP)):
        q = (x+dx, z+dz)
        if q in sgrid:
            yield q, math.hypot(dx, dz)

def edge_cost(p, q, dist):
    dh = abs(sgrid[q] - sgrid[p])
    grade = dh / dist
    cost = dh + 0.30 * dist
    if grade > 0.10:
        cost += (grade - 0.10) ** 2 * 4000.0 * dist
    return cost

dist = {START: 0.0}
prev = {}
pq = [(0.0, START)]
while pq:
    d, p = heapq.heappop(pq)
    if d > dist.get(p, 1e18):
        continue
    if p == GOAL:
        break
    for q, dd in neighbors(p):
        nd = d + edge_cost(p, q, dd)
        if nd < dist.get(q, 1e18):
            dist[q] = nd
            prev[q] = p
            heapq.heappush(pq, (nd, q))

assert GOAL in prev, "no route found"
path = [GOAL]
while path[-1] != START:
    path.append(prev[path[-1]])
path.reverse()
plen = [0.0]
for i in range(1, len(path)):
    plen.append(plen[-1] + math.hypot(path[i][0]-path[i-1][0], path[i][1]-path[i-1][1]))
print("raw path points:", len(path), " length: %.0f m" % plen[-1])
print("smoothed height start %.1f goal %.1f (raw goal %.1f)" % (
    sgrid[START], sgrid[GOAL], grid[GOAL]))

def perp_dist(p, a, b):
    ax, az = a; bx, bz = b; px, pz = p
    dx, dz = bx-ax, bz-az
    L2 = dx*dx + dz*dz
    if L2 == 0: return math.hypot(px-ax, pz-az)
    t = max(0.0, min(1.0, ((px-ax)*dx + (pz-az)*dz) / L2))
    return math.hypot(px-(ax+t*dx), pz-(az+t*dz))

def rdp(pts, eps):
    if len(pts) < 3: return pts
    dmax, idx = 0.0, 0
    for i in range(1, len(pts)-1):
        d = perp_dist(pts[i], pts[0], pts[-1])
        if d > dmax: dmax, idx = d, i
    if dmax > eps:
        return rdp(pts[:idx+1], eps)[:-1] + rdp(pts[idx:], eps)
    return [pts[0], pts[-1]]

wps = rdp(path, 60.0)
print("waypoints after RDP(60m):", len(wps))
pts = np.array(wps, dtype=float)
nat = np.array([sgrid[(int(round(x)), int(round(z)))] for x, z in wps])
seg = np.hypot(np.diff(pts[:,0]), np.diff(pts[:,1]))
cum = np.concatenate([[0.0], np.cumsum(seg)])
prof = nat.copy()
prof[0] = nat[0]
for i in range(1, len(prof)):
    lo = prof[i-1] + 0.02 * seg[i-1]
    hi = prof[i-1] + 0.12 * seg[i-1]
    prof[i] = min(max(nat[i], lo), hi)
for i in range(len(prof)-2, -1, -1):
    hi = prof[i+1] - 0.02 * seg[i]
    lo = prof[i+1] - 0.12 * seg[i]
    prof[i] = min(max(prof[i], lo), hi)
for _ in range(2):
    s = prof.copy()
    s[1:-1] = (prof[:-2] + 2*prof[1:-1] + prof[2:]) / 4.0
    prof = s
    for i in range(1, len(prof)):
        prof[i] = max(prof[i], prof[i-1] + 0.01*seg[i-1])
        prof[i] = min(prof[i], prof[i-1] + 0.12*seg[i-1])
# force the summit to the real summit height (570) and trailhead to 13
prof[-1] = 570.0
prof[0] = 13.0
# re-monotonize after forcing endpoints (walk back from summit)
for i in range(len(prof)-2, -1, -1):
    prof[i] = min(prof[i], prof[i+1] - 0.01*seg[i])
for i in range(1, len(prof)):
    prof[i] = max(prof[i], prof[i-1] + 0.01*seg[i-1])
    prof[i] = min(prof[i], prof[i-1] + 0.12*seg[i-1])
print("total path length: %.0f m  climb: %.0f m  avg grade: %.1f%%" % (
    cum[-1], prof[-1]-prof[0], 100*(prof[-1]-prof[0])/cum[-1]))
grades = np.diff(prof)/seg*100
print("grade min %.1f%% max %.1f%%" % (grades.min(), grades.max()))
# cut/fill vs ORIGINAL grid along the raw path
cut = fill = 0.0; maxcut = maxfill = 0.0
for i, p in enumerate(path):
    j = min(max(bisect.bisect_right(cum, plen[i]) - 1, 0), len(prof)-2)
    t = (plen[i]-cum[j])/max(seg[j], 1e-6)
    pr = prof[j]*(1-t) + prof[j+1]*t
    d = grid[p] - pr
    if d > 0: cut += d; maxcut = max(maxcut, d)
    else: fill += -d; maxfill = max(maxfill, -d)
n = len(path)
print("vs ORIGINAL grid: mean |cut| %.1f m  mean |fill| %.1f m  max cut %.1f  max fill %.1f" % (
    cut/n, fill/n, maxcut, maxfill))
# same vs SMOOTHED grid (what the corridor will look like after the blur band)
cut = fill = 0.0; maxcut = maxfill = 0.0
for i, p in enumerate(path):
    j = min(max(bisect.bisect_right(cum, plen[i]) - 1, 0), len(prof)-2)
    t = (plen[i]-cum[j])/max(seg[j], 1e-6)
    pr = prof[j]*(1-t) + prof[j+1]*t
    d = sgrid[p] - pr
    if d > 0: cut += d; maxcut = max(maxcut, d)
    else: fill += -d; maxfill = max(maxfill, -d)
print("vs SMOOTHED grid: mean |cut| %.1f m  mean |fill| %.1f m  max cut %.1f  max fill %.1f" % (
    cut/n, fill/n, maxcut, maxfill))

print("\n# WAYPOINTS (x, z, smoothed_h, profile_h)")
for (x, z), nn, pp in zip(wps, nat, prof):
    print("    Vector3(%d, 0, %d), # smooth %.0f -> prof %.0f" % (x, z, nn, pp))
with open("tests/trail_waypoints.txt", "w") as f:
    f.write("# x, z, profile_h\n")
    for (x, z), pp in zip(wps, prof):
        f.write("%d, %d, %.1f\n" % (x, z, pp))
print("\nwrote tests/trail_waypoints.txt")
