import type { ContentfulStatusCode } from "hono/utils/http-status";

/** An error the client can act on. [code] is stable; the app translates it. */
export class ApiError extends Error {
  readonly status: ContentfulStatusCode;
  readonly code: string;
  readonly detail: Record<string, unknown>;

  constructor(status: ContentfulStatusCode, code: string, detail: Record<string, unknown> = {}) {
    super(code);
    this.status = status;
    this.code = code;
    this.detail = detail;
  }
}
