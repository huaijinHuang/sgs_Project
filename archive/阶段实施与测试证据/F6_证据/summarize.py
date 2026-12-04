from pathlib import Path
from collections import defaultdict
import hashlib, json

ROOT = Path('D:/sgs_Project')
path = ROOT / '.local/F6/statistics_final/results.json'
data = json.loads(path.read_text(encoding='utf-8'))
assert data['completed_rows'] == data['planned_games'] == 64
assert data['failures'] == data['objects_delta'] == 0
assert all(row['ok'] and row['illegal_inputs'] == 0 for row in data['games'])
original = json.loads((ROOT / '.local/F6/statistics/results.json').read_text(encoding='utf-8'))
assert original['failures'] == 0
def key(row): return (row['seats'],row['seed'],row['focal_seat'],row.get('focal_policy',''),row['level'])
old = {key(row):row for row in original['games']}
changed = [key(row) for row in data['games'] if row['summaries'] != old[key(row)]['summaries']]

def victory_camp(row): return row['victory']['winning_camp']
table = []
for seats in (5,8):
    for level in ('easy','normal','hard'):
        group = [r for r in data['games'] if r['seats']==seats and r['level']==level]
        table.append({'seats':seats,'difficulty':level,'games':len(group),
                      'games_per_minute':60e6*len(group)/sum(r['total_game_us'] for r in group),
                      'decision_max_ms':max(r['decision_us']['max'] for r in group)/1000,
                      'setup_max_ms':max(r['setup_us'] for r in group)/1000,
                      'session_static_peak_delta_MB':max(r['session_static_peak_delta_bytes'] for r in group)/1e6,
                      'tick_max_ms':max(r['tick_us']['max'] for r in group)/1000})

strata = defaultdict(lambda: {'games':0,'wins':0})
pairs = defaultdict(dict)
for row in data['games']:
    if row['focal_seat']<0: continue
    participant = next(p for p in row['participants'] if p['seat']==row['focal_seat'])
    win = participant['camp']==victory_camp(row)
    sk = (row['seats'], participant['identity'], row['focal_policy'])
    strata[sk]['games'] += 1
    strata[sk]['wins'] += int(win)
    pairs[(row['seats'],row['seed'],row['focal_seat'])][row['focal_policy']]=win
pair_counts = defaultdict(int)
for pair in pairs.values():
    assert set(pair)=={'hard','hash'}
    pair_counts['hard_only' if pair['hard'] and not pair['hash'] else 'hash_only' if pair['hash'] and not pair['hard'] else 'both' if pair['hard'] else 'neither']+=1
summary = {'source':path.relative_to(ROOT).as_posix(),'table':table,
           'timing_shares':{'choose_percent_of_total_game':100*sum(r['decision_us']['count']*r['decision_us']['mean'] for r in data['games'])/sum(r['total_game_us'] for r in data['games']),
                            'tick_percent_of_total_game':100*sum(r['tick_us']['count']*r['tick_us']['mean'] for r in data['games'])/sum(r['total_game_us'] for r in data['games'])},
           'focal_identity_strata':[{'seats':s,'identity':i,'policy':p,**v} for (s,i,p),v in sorted(strata.items())],
           'descriptive_pair_counts':dict(pair_counts),'independent_seed_blocks':4,
           'pre_spy_fix_changed_summaries':[list(k) for k in changed],
           'policy_tuning_note':'final run includes spy relation order corrected in policy:2 and harvest short-deck contract repair; preliminary policy:1 outcomes preserved, not frozen F6 baselines',
           'note':'Descriptive only. Deterministic hash baseline, correlated seats, no random-AI significance pass.'}
(ROOT / '.local/F6/statistics_summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(summary,ensure_ascii=False,indent=2))
