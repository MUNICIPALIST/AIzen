import sys,importlib
for n in sys.argv[1:]:
    for m in('mobs_a','mobs_b','mobs_c','mobs_d'):
        try: q=importlib.import_module(m)
        except ModuleNotFoundError as e:
            if e.name!=m: raise
            continue
        if hasattr(q,n): getattr(q,n)().save(); break
