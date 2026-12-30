"""Small decisions by the Jev model: which option is meant."""
import json, os, re
from urllib.request import Request, urlopen

JEV, MODEL = os.getenv("JEV_URL"), os.getenv("JEV_MODEL")


def jev(question, options, **state):
    """The option Jev is sure about, as (index, its probability), or (None, the best one)."""
    if not JEV or not MODEL or not options:
        return None, 0
    names = {f"b{n}": o for n, o in enumerate(options[:25])}
    ask = {"model": MODEL, "state": state, "questions": {"a": {"type": "choice", "instructions": question, "criteria": names | {"none": "None of them"}}}}
    try:
        a = json.load(urlopen(Request(JEV + "/v1/systemone", json.dumps(ask).encode(), {"Content-Type": "application/json"}), timeout=60))["answers"]["a"]
    except OSError as e:
        print("Jev does not answer:", e)
        return None, 0
    ranked = sorted(((p, k) for k, p in a["probabilities"].items() if k != "none"), reverse=True)
    sure = a["choice"] == ranked[0][1] and ranked[0][0] >= 0.7 and (len(ranked) < 2 or ranked[1][0] < 0.1)
    return (int(ranked[0][1][1:]) if sure else None), ranked[0][0]


def match(want, options, label):
    """Which option means this? Equal text first, Jev for the rest."""
    low = [o.casefold() for o in options]
    if want.casefold() in low:
        return low.index(want.casefold())
    words = set(re.findall(r"\w+", want.casefold()))
    near = sorted(range(len(options)), key=lambda n: -len(words & set(re.findall(r"\w+", low[n]))))[:25]
    n, _ = jev(f"Which option means the same as: {want}", [options[i] for i in near], field=label, answer=want)
    return None if n is None else near[n]
