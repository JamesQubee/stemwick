import { createHmac } from "node:crypto";

export const payosHmac = (data: string, key: string) => createHmac("sha256", key).update(data).digest("hex");

/** payOS signs "sort by key, join as key=value with &, missing values are empty". */
export function payosSortedData(data: Record<string, unknown>): string {
  return Object.keys(data)
    .sort()
    .map((k) => {
      const v = data[k];
      return `${k}=${v === null || v === undefined ? "" : typeof v === "object" ? JSON.stringify(v) : String(v)}`;
    })
    .join("&");
}
