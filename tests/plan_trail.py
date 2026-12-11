#!/usr/bin/env python3
"""v1.0.0 Update 3 W1 — plan the summit trail from the baked height grid.

Route = path from trailhead (500,-1450) to summit (500,-3400) that
minimises wasted climbing and steep steps, i.e. follows contours and
switchbacks instead of going straight up a ridge face.  Edge cost:
  |dh|                       (wasted climb is expensive)
+ steep penalty: (|dh|/25 - 0.10)^2 * 4000 when grade > 10%
+ 0.05 per step              (prefer shorter routes on ties)
Then the polyline is simplified (Ramer-Douglas-Peucker) to waypoints,
a monotonic profile (grade 2..12%) is fitted, and cut/fill stats are
reported.  Output: trail waypoints as GDScript + stats.
"""
import csv, heapq, math, sys

XS, ZS = [], []
grid = {}
with open("tests/probe_u3_grid.csv") as f:
    r = csv.reader(f)
    header = next(r)
    XS = [int(v) for v in header[1:]]
    for row in r:
        z = int(row[0])
        ZS.append(z)
        for x, v in zip(XS, row[1:]):
            grid[(x, z)] = float(v)

def h(x, z):
    return grid.get((x, z))

START = (500, -1450)
GOAL = (500, -3400)
STEP = 25

def neighbors(p):
    x, z = p
    for dx, dz in ((STEP,0),(-STEP,0),(0,STEP),(0,-STEP),
                   (STEP,STEP),(STEP,-STEP),(-STEP,STEP),(-STEP,-STEP)):
        q = (x+dx, z+dz)
        if q in grid:
            yield q, math.hypot(dx, dz)

def edge_cost(p, q, dist):
    dh = abs(grid[q] - grid[p])
    grade = dh / dist
    cost = dh + 0.05 * dist
    if grade > 0.10:
        cost += (grade - 0.10) ** 2 * 4000.0 * dist
    return cost

# Dijkstra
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
print("raw path points:", len(path), " length: %.0f m" % sum(
    math.hypot(path[i+1][0]-path[i][0], path[i+1][1]-path[i][1]) for i in range(len(path)-1)))
print("natural height start %.1f goal %.1f" % (grid[START], grid[GOAL]))

# Ramer-Douglas-Peucker simplify (tolerance 30 m)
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

wps = rdp(path, 30.0)
print("waypoints after RDP(30m):", len(wps))

# Profile: sample natural height at each waypoint, monotonize 2..12% grade
import numpy as np
pts = np.array(wps, dtype=float)
nat = np.array([grid[(int(round(x)), int(round(z)))] for x, z in wps])
seg = np.hypot(np.diff(pts[:,0]), np.diff(pts[:,1]))
cum = np.concatenate([[0.0], np.cumsum(seg)])
prof = nat.copy()
# forward pass: enforce min grade 2% and max 12%
prof[0] = nat[0]
for i in range(1, len(prof)):
    lo = prof[i-1] + 0.02 * seg[i-1]
    hi = prof[i-1] + 0.12 * seg[i-1]
    prof[i] = min(max(nat[i], lo), hi)
# backward pass: don't exceed 12% coming down from the summit side
for i in range(len(prof)-2, -1, -1):
    hi = prof[i+1] - 0.02 * seg[i]
    lo = prof[i+1] - 0.12 * seg[i]
    prof[i] = min(max(prof[i], lo), hi)
# light smoothing of the profile (3-point moving average x2) then re-monotonize
for _ in range(2):
    s = prof.copy()
    s[1:-1] = (prof[:-2] + 2*prof[1:-1] + prof[2:]) / 4.0
    prof = s
    for i in range(1, len(prof)):
        prof[i] = max(prof[i], prof[i-1] + 0.01*seg[i-1])
        prof[i] = min(prof[i], prof[i-1] + 0.12*seg[i-1])
print("total path length: %.0f m  climb: %.0f m  avg grade: %.1f%%" % (
    cum[-1], prof[-1]-prof[0], 100*(prof[-1]-prof[0])/cum[-1]))
grades = np.diff(prof)/seg*100
print("grade min %.1f%% max %.1f%%" % (grades.min(), grades.max()))
# cut/fill along the raw path (natural vs interpolated profile)
cut, fill = 0.0, 0.0
maxcut = maxfill = 0.0
for i, p in enumerate(path):
    # profile at this path point: interpolate along cum by nearest waypoint
    # (approximate: use nearest waypoint index via path position)
    pass
# sample natural along path vs profile by arclength
plen = [0.0]
for i in range(1, len(path)):
    plen.append(plen[-1] + math.hypot(path[i][0]-path[i-1][0], path[i][1]-path[i-1][1]))
import bisect
for i, p in enumerate(path):
    j = bisect.bisect_right(cum, plen[i]) - 1
    j = min(max(j, 0), len(prof)-2)
    t = (plen[i]-cum[j])/max(seg[j], 1e-6)
    pr = prof[j]*(1-t) + prof[j+1]*t
    d = grid[p] - pr
    if d > 0:
        cut += d; maxcut = max(maxcut, d)
    else:
        fill += -d; maxfill = max(maxfill, -d)
n = len(path)
print("mean |cut| along path: %.1f m  mean |fill|: %.1f m  max cut %.1f  max fill %.1f" % (
    cut/n, fill/n, maxcut, maxfill))

print("\n# WAYPOINTS (x, z, natural_h, profile_h)")
for (x, z), nn, pp in zip(wps, nat, prof):
    print("    Vector3(%d, 0, %d), # nat %.0f -> prof %.0f" % (x, z, nn, pp))
with open("tests/trail_waypoints.txt", "w") as f:
    f.write("# x, z, profile_h\n")
    for (x, z), pp in zip(wps, prof):
        f.write("%d, %d, %.1f\n" % (x, z, pp))
print("\nwrote tests/trail_waypoints.txt")
