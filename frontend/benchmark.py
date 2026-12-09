import argparse, csv, json, subprocess, os

# ---------- CONFIG ----------
PACKAGE_ID    = "0xafc6def164954c079e3ed2794fa4817b1f4d5123ee70c6832577619632e0e615"
COLLECTION_ID = "0x43a54ab53d1eea05bae21989891c5ce5e6ab3634ce3df4b497299522339be091"
CLOCK_ID      = "0x6"
MODULE        = "cti_package"
CONSUMER_ALIAS = "ronin-consumer"
GAS_BUDGET    = "100000000"  # 0.1 SUI cap per tx
CSV_PATH      = "../results/benchmark_results.csv"
RAW_DIR       = "../results/raw"

# structure -> (cti_index, function name)
STRUCTURES = {
    "direct_df":  (0, "access_direct_df_cti"),
    "direct_dof": (1, "access_direct_dof_cti"),
    "bag_df":     (2, "access_bag_df_cti"),
    "bag_dof":    (3, "access_bag_dof_cti"),
    "table_df":   (4, "access_table_df_cti"),
    "table_dof":  (5, "access_table_dof_cti"),
}

COLUMNS = ["structure", "cti_index", "request_count", "transaction_number",
           "transaction_digest", "suiscan_link", "computation_fee_mist",
           "storage_fee_mist", "storage_rebate_mist", "total_fee_mist",
           "total_fee_sui", "status"]

def sui(*args):
    res = subprocess.run(["sui", *args], capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(res.stderr.strip())
    return res.stdout

def access_once(function, cti_index):
    out = sui("client", "call",
              "--package", PACKAGE_ID, "--module", MODULE, "--function", function,
              "--args", COLLECTION_ID, str(cti_index), CLOCK_ID,
              "--gas-budget", GAS_BUDGET, "--json")
    # stdout may contain non-JSON warning lines before the JSON object
    return json.loads(out[out.index("{"):])

def run(structure, n):
    cti_index, function = STRUCTURES[structure]
    os.makedirs(RAW_DIR, exist_ok=True)

    sui("client", "switch", "--address", CONSUMER_ALIAS)  # consumer sends the txs

    rows = []
    for i in range(1, n + 1):
        try:
            tx = access_once(function, cti_index)
            with open(f"{RAW_DIR}/{structure}_n{n}_tx{i}.json", "w") as f:
                json.dump(tx, f, indent=2)

            gas = tx["effects"]["gasUsed"]
            comp   = int(gas["computationCost"])
            stor   = int(gas["storageCost"])
            rebate = int(gas["storageRebate"])
            total  = comp + stor - rebate
            digest = tx["digest"]
            status = tx["effects"]["status"]["status"]
            rows.append([structure, cti_index, n, i, digest,
                         f"https://suiscan.xyz/testnet/tx/{digest}",
                         comp, stor, rebate, total, total / 1e9, status])
            print(f"[{i}/{n}] {status} total={total} MIST  {digest}")
        except Exception as e:
            rows.append([structure, cti_index, n, i, "", "", 0, 0, 0, 0, 0, f"error: {e}"])
            print(f"[{i}/{n}] FAILED: {e}")

    new_file = not os.path.exists(CSV_PATH)
    os.makedirs(os.path.dirname(CSV_PATH), exist_ok=True)
    with open(CSV_PATH, "a", newline="") as f:
        w = csv.writer(f)
        if new_file:
            w.writerow(COLUMNS)
        w.writerows(rows)

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--structure", choices=STRUCTURES, required=True)
    p.add_argument("-n", type=int, default=10)
    a = p.parse_args()
    run(a.structure, a.n)