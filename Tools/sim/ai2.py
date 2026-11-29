import sim
from sim import dist, T, terr, INF, odds, FACES

def exposure(g, u, h):
    """Expected hits enemies could inflict on unit u if it stood at h (ignores LOS for speed)."""
    tt = T[terr(h)]; tot = 0.0
    for e in g.units.values():
        if e['side'] == u['side']: continue
        r = dist(e['pos'], h)
        if r < 1 or r > INF['range'] + 1: continue
        r = max(1, r - 1)  # they may step 1 closer and fire
        close = r == 1
        iS = tt[3] if close else tt[2]
        tot += odds(INF['dice'][r-1], close, iS, 0, 99)[0]
    return tot

def attack_value(p, mode):
    return p['eh'] + p['rc'] * 0.3 + p['ec'] * 2.0

def best_attack_from(g, u, h, cost):
    old = u['pos']; oldm = g.moved.get(u['id'])
    u['pos'] = h
    if cost: g.moved[u['id']] = cost
    ps = g.attacks(u['id'])
    u['pos'] = old
    if oldm is None: g.moved.pop(u['id'], None)
    else: g.moved[u['id']] = oldm
    return max((attack_value(p, 0) for p in ps), default=0.0), (max(ps, key=lambda p: attack_value(p, 0)) if ps else None)

def ai(g, risk=0.35, push=0.25):
    me = g.active
    if g.phase == 'card': return sim.ai(g)
    enemies = [u for u in g.units.values() if u['side'] != me]
    best = None  # (value, cmd) best attack
    bm = None    # best move — all movement precedes battle
    for u in [u for u in g.units.values() if u['side'] == me and g.can_act(u)]:
        if u['id'] in g.attacked: continue
        base_exp = exposure(g, u, u['pos'])
        # stay and fire
        v, p = best_attack_from(g, u, u['pos'], 0) if u['id'] in g.moved or True else (0, None)
        if p and u['id'] not in g.moved or (p and g.moved.get(u['id'], 0) <= INF['move_fire']):
            cand = (v, ('attack', p))
            if v > 0.15 and (not best or cand[0] > best[0]): best = cand
        if u['id'] in g.moved: continue
        dmin = min(dist(e['pos'], u['pos']) for e in enemies)
        for h, c in g.moves(u['id']).items():
            exp = exposure(g, u, h)
            nd = min(dist(e['pos'], h) for e in enemies)
            adv = (dmin - nd) * push
            if c <= INF['move_fire']:
                av, _ = best_attack_from(g, u, h, c)
                val = av - v + adv - risk * (exp - base_exp)  # improvement over firing in place
            else:
                val = adv * 1.5 - risk * (exp - base_exp) - (v if v > 0.15 else 0)
            val += T[terr(h)][2] * 0.1
            if val > 0.2 and (not bm or val > bm[0]): bm = (val, ('move', u['id'], h))
    return bm[1] if bm else (best[1] if best else ('end',))
