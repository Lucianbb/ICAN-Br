"""Exporta os retornos logaritmicos usados na GWPE e na MF-DFA (arquivos .dat, uma coluna).

Le o ICAN-Br.xlsx gerado por R/calcular_icanbr.R (com ABAS_AUXILIARES <- TRUE) e a serie do
cambio do BCB e grava, em resultados/retornos/, os retornos desde 03/01/2011 (secoes 7.8 e 8.3):
    ICAN_R_logret_2011.dat               ICAN-Br R
    ICAN_US_suinosBCB_logret_2011.dat    ICAN-Br US (suino em dolares pela taxa do BCB)
    ICAN_US_BCB_logret_2011.dat          ICAN-Br US (BCB): todos os precos em R$ / taxa do BCB
                                         (calculado aqui, pelo mesmo metodo do indice; Apendice D)
    Cambio_BCB_logret_2011.dat           taxa de cambio de venda do BCB
Uso:  python python/exportar_retornos.py data/ICAN-Br.xlsx data/Cambio_BCB.xlsx
"""
import sys
from pathlib import Path
import numpy as np
import pandas as pd
from sensibilidade_10x9 import ler, indice

INICIO = "2011-01-03"


def main(ican="data/ICAN-Br.xlsx", cambio="data/Cambio_BCB.xlsx",
         saida="resultados/retornos"):
    Path(saida).mkdir(parents=True, exist_ok=True)
    df = pd.read_excel(ican, sheet_name="ICAN-Br", index_col=0, parse_dates=True)
    cb = pd.read_excel(cambio, index_col=0, parse_dates=True).iloc[:, 0].dropna()
    PR, _, vbp = ler(ican)                                   # precos em R$ e VBP
    fx = cb.reindex(PR.index).ffill(limit=5)                 # cambio do dia (repete ate 5 dias)
    series = {"ICAN_R_logret_2011.dat": df["ICAN-Br R"],
              "ICAN_US_suinosBCB_logret_2011.dat": df["ICAN-Br US"],
              "ICAN_US_BCB_logret_2011.dat": indice(PR.div(fx, axis=0), vbp)}
    series["Cambio_BCB_logret_2011.dat"] = cb[cb.index >= INICIO]    # datas proprias do BCB
    for nome, s in series.items():
        r = np.diff(np.log(s.dropna().values))
        np.savetxt(Path(saida) / nome, r, fmt="%.15g")
        print(f"{nome}: {len(r)} retornos")


if __name__ == "__main__":
    main(*sys.argv[1:])
