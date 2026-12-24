import os
import re
import subprocess
import sys

import pandas as pd
from Bio import SeqIO

# The TANGO executable sits next to this script. Snakemake runs a temporary
# copy of the script, so the original location comes from snakemake.scriptdir.
# The binary shipped here is a macOS x86-64 build; on any other platform put
# the matching build from http://tango.crg.es in its place, or point TANGO_BIN
# at it.
TANGO = os.environ.get(
    "TANGO_BIN", os.path.join(snakemake.scriptdir, "tango2_3_1")
)

NO_RESULT = " NA NA NA NA NA NA"

rows = []
created = []

for seq in SeqIO.parse(snakemake.input[0], "fasta"):
    if "X" in seq.seq:
        rows.append([seq.id, NO_RESULT])
        continue

    try:
        p = subprocess.run(
            [TANGO, seq.id, "ct=N", "nt=N", "ph=7", "te=298", "io=0.05",
             "seq=" + str(seq.seq)],
            stdout=subprocess.PIPE,
            text=True,
        )
    except OSError as e:
        sys.exit(f"Could not run TANGO at '{TANGO}': {e}. The binary in this "
                 "repository is a macOS x86-64 build; get the build for your "
                 "platform from http://tango.crg.es and set TANGO_BIN to it.")

    created.append(seq.id + ".txt")

    lines = [line for line in p.stdout.splitlines() if line.strip()]
    if not lines:
        rows.append([seq.id, NO_RESULT])
    else:
        rows.append([seq.id, re.sub("[A-Z]", "", lines[-1])])

df = pd.DataFrame(rows)
dfs = df[1].str.strip().str.split(r"\s+", expand=True)
df = pd.concat([df[0], dfs], axis=1)

columns = ["name", "agg", "amylo", "turn", "helix", "helagg", "beta"]
df.columns = columns
df = df.iloc[:, 1:]
df.to_csv(snakemake.output[0], index=False)

# Remove only the per-sequence files TANGO wrote in the working directory.
for file in created:
    if os.path.isfile(file):
        os.remove(file)
