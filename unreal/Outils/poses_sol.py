"""Poses des quatre personnages à fouiller. Les dimensions sont en mètres."""
import numpy as np


def coucher(parts, name):
    # La pose de référence de ce lot regarde +Z. Soutenir le dos, l'occiput,
    # les coudes et les talons, puis détendre séparément les deux côtés.
    direction = -1 if name in ('blouse', 'soldat') else 1
    all_p = np.vstack([p for _, _, p, _ in parts])
    height = all_p[:,1].max()
    result = []
    for i, prim, points, normals in parts:
        p = points.copy()
        n = normals.copy()
        def smooth(x):
            k = np.clip(x, 0, 1)
            return k*k*(3-2*k)

        def turn(a, b, x, y, angle):
            c, s = np.cos(angle), np.sin(angle)
            px, py = p[:,a]-x, p[:,b]-y
            p[:,a],p[:,b] = x+px*c-py*s, y+px*s+py*c
            nx, ny = n[:,a].copy(), n[:,b].copy()
            n[:,a],n[:,b] = nx*c-ny*s, nx*s+ny*c

        x, y = points[:,0]*direction, points[:,1]*(1.78/height)
        neck = smooth((y-1.49)/.14)
        turn(0, 2, 0., -.04, direction*.71*neck)
        turn(0, 1, 0., 1.52, -.15*direction*neck)
        for side in (-1, 1):
            arm = smooth((x*side-.26)/.095)*smooth((y-.5)/.14)*smooth((1.56-y)/.17)
            turn(0, 1, .34*direction*side, 1.16, direction*side*(.26 if side==1 else -.24)*arm*smooth((1.29-y)/.2))
            turn(0, 1, .2*direction*side, 1.47, direction*side*(.32 if side==1 else .14)*arm)
            leg = smooth((.84-y)/.34)*smooth((side*x+.05)/.12)*(1.-arm)
            turn(0, 1, .16*direction*side, .8, direction*side*(.13 if side==-1 else -.06)*leg)
            turn(0, 2, .26*direction*side, 0., -.57*direction*side*leg*smooth((.27-y)/.21))
            if side==-1:
                p[:,2] += .11*leg*np.exp(-((y-.44)/.21)**2)
        # Recaler les points d'appui sur une enveloppe lisse pour conserver les vêtements.
        p = p[:,[0,2,1]] * [1,1,-1]
        n = n[:,[0,2,1]] * [1,1,-1]
        p[:,2] += height*.5
        result.append((i, prim, p, n))
    cloud=np.vstack([p for _,_,p,_ in result])
    levels=np.linspace(-height*.5,height*.5,19)
    ground=np.array([np.quantile(cloud[np.abs(cloud[:,2]-t)<.092,1],.005) for t in levels])
    for _,_,p,_ in result:
        p[:,1]-=np.interp(p[:,2],levels,ground)
        p[:,1]=np.maximum(.001,p[:,1]+.002)
    return result
