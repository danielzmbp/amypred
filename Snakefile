from Bio import SeqIO
import pandas as pd

samples, = glob_wildcards("samples/{sample}.faa")

localrules: seqlength, amylogram, appnn, tango, merge

rule all:
    input:
        expand("results/{sample}.csv", sample=samples)

rule seqlength:
    input:
        "samples/{sample}.faa"
    output:
        temp("results/{sample}_length.csv")
    run:
        s = []
        n = []
        for i in SeqIO.parse(input[0],"fasta"):
            s.append(len(i.seq))
            n.append(i.id)
        df = pd.DataFrame({'name':n,'length':s})
        df.to_csv(output[0],index=False)

rule amylogram:
    input:
        "samples/{sample}.faa"
    output:
        temp("results/{sample}_amylogram.csv")
    threads: 6
    conda:
        "envs/amylogram.yaml"
    script:
        "scripts/amylogram.R"

rule appnn:
    input:
        "samples/{sample}.faa"
    output:
       temp("results/{sample}_appnn.csv")
    conda:
        "envs/appnn.yaml"
    script:
        "scripts/appnn.R"

rule tango:
    input:
        "samples/{sample}.faa"
    output:
        temp("results/{sample}_tango.csv")
    conda:
        "envs/tango.yaml"
    script:
        "scripts/tango.py"
rule merge:
    input:
        amylogram= "results/{sample}_amylogram.csv",
        appnn= "results/{sample}_appnn.csv",
        tango= "results/{sample}_tango.csv",
        length= "results/{sample}_length.csv",

    output:
        out = "results/{sample}.csv"
    run:
        s = []
        def read_fasta(csv):
            s.append(pd.read_csv(str(csv), index_col=False))

        for att,value in input.items():
            read_fasta(value)

        # the predictors return one row per sequence, in input order, so the
        # columns are joined by position: stop rather than silently misalign
        lengths = {len(df) for df in s}
        if len(lengths) > 1:
            raise ValueError(
                f"The predictors returned different numbers of rows ({sorted(lengths)}); "
                "the results cannot be merged by position."
            )

        pd.concat(s,axis=1).set_index("name").to_csv(output.out)
