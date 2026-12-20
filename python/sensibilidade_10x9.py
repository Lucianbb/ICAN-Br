"""Teste de sensibilidade do ICAN-Br: indice com 10 e com 9 commodities (sem o suino vivo).

Recalcula o indice com as nove commodities restantes, pelo mesmo metodo do Capitulo 5 (VBP medio
de tres anos deflacionado pelo IPCA, piso de 1%, teto de 25%, revisao trimestral sem salto), com
os pesos refeitos apenas entre as nove, e compara com a versao de dez nos niveis, nos retornos e
nas medidas de complexidade (GWPE e MF-DFA). Resultados: Apendice E da tese.

Entrada: ICAN-Br.xlsx gerado por R/calcular_icanbr.R (abas Precos_BRL, Precos_USD e
VBP_2008_2025_IPCA). Uso:  python python/sensibilidade_10x9.py data/ICAN-Br.xlsx
A versao de 9 em US$ usa apenas series nativas do Cepea (sem conversao cambial).
"""
import sys
import unicodedata
import numpy as np
import pandas as pd
from gwpe import gwpe
from mfdfa import mfdfa_completo

TETO, PISO, JANELA = 0.25, 0.01, 3

def pesos(media):
    """Pesos finais com piso e teto (equacao de um unico parametro, por iteracao)."""
    bruto = media / media.sum(); fixos = {}
    while True:
        livres = [c for c in bruto.index if c not in fixos]
        resto = 1 - sum(fixos.values())
        w = pd.Series({c: fixos.get(c, bruto[c] / bruto[livres].sum() * resto)
                       for c in bruto.index})
        ruins = [c for c in livres if w[c] > TETO + 1e-12 or w[c] < PISO - 1e-12]
        if not ruins:
            return w
        for c in ruins:
            fixos[c] = TETO if w[c] > TETO else PISO

def indice(P, vbp):
    """P: precos (datas x commodities, sem NA); vbp: VBP anual deflacionado pelo IPCA."""
    ano = P.index.year.values
    per = ano * 10 + (P.index.month.values - 1) // 3          # trimestre
    pw = lambda y: pesos(vbp.loc[y - JANELA:y - 1, P.columns].mean())   # media movel
    X = P.values; idx = np.zeros(len(P))
    q = pw(ano[0]).values * 100 / X[0]                         # quantidades na data-base
    for t in range(len(P)):
        idx[t] = (q * X[t]).sum()
        if t < len(P) - 1 and per[t + 1] != per[t]:           # revisao trimestral
            q = pw(ano[t + 1]).values * idx[t] / X[t]         # sem salto
    return pd.Series(idx, index=P.index)

def sensibilidade(P10, vbp, excluir="Suinos"):
    P9 = P10.drop(columns=excluir)                             # mesma agenda de datas
    i10, i9 = indice(P10, vbp), indice(P9, vbp)                # pesos refeitos entre as 9
    r10, r9 = np.diff(np.log(i10.values)), np.diff(np.log(i9.values))
    return dict(final_10=i10.iloc[-1], final_9=i9.iloc[-1],
                cor_nivel=np.corrcoef(i10, i9)[0, 1], cor_ret=np.corrcoef(r10, r9)[0, 1],
                tracking_error=(r9 - r10).std(ddof=1) * np.sqrt(252),
                vol_10=r10.std(ddof=1) * np.sqrt(252), vol_9=r9.std(ddof=1) * np.sqrt(252))


def sem_acento(t):
    return unicodedata.normalize("NFKD", str(t)).encode("ascii", "ignore").decode()


def ler(arquivo):
    """Precos em R$ e em US$ (datas x commodities) e VBP anual (ano x commodities)."""
    pr = pd.read_excel(arquivo, sheet_name="Precos_BRL", index_col=0, parse_dates=True)
    pu = pd.read_excel(arquivo, sheet_name="Precos_USD", index_col=0, parse_dates=True)
    vbp = pd.read_excel(arquivo, sheet_name="VBP_2008_2025_IPCA", index_col=0)
    vbp.index = vbp.index.astype(int)
    for df in (pr, pu, vbp):
        df.columns = [sem_acento(c) for c in df.columns]      # "Suínos" -> "Suinos"
    pr = pr.dropna()
    return pr, pu.loc[pr.index], vbp


def complexidade(r):
    """H, C e h(q = 2) dos retornos r, e a largura Delta h = h(-10) - h(10)."""
    q, H, C = gwpe(r)
    h, _, _, _ = mfdfa_completo(r)
    i2 = int(np.argmin(np.abs(q - 2)))
    return dict(H2=H[i2], C2=C[i2], h2=h[i2], delta_h=h[0] - h[-1])


if __name__ == "__main__":
    arquivo = sys.argv[1] if len(sys.argv) > 1 else "data/ICAN-Br.xlsx"
    PR, PU, VBP = ler(arquivo)
    for nome, P in (("R", PR), ("US", PU)):
        res = sensibilidade(P, VBP)
        print(nome, {k: round(float(v), 4) for k, v in res.items()})
        r10 = np.diff(np.log(indice(P, VBP).values))
        r9 = np.diff(np.log(indice(P.drop(columns="Suinos"), VBP).values))
        print("  10:", {k: round(float(v), 4) for k, v in complexidade(r10).items()})
        print("   9:", {k: round(float(v), 4) for k, v in complexidade(r9).items()})
