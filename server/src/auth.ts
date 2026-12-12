// Who is asking. With Supabase configured the app signs in anonymously there and sends its JWT;
// without it, the server issues its own guest token. Either way a guest only ever sees guest data.
import { createRemoteJWKSet, jwtVerify, SignJWT } from "jose";
import { config } from "./env.ts";
import { ApiError } from "./errors.ts";

const secret = new TextEncoder().encode(`guest:${config.appSecret}`);
const issuer = "stemwick";
let keys: ReturnType<typeof createRemoteJWKSet> | undefined;

export async function issueGuest(): Promise<{ token: string; userId: string }> {
  const userId = crypto.randomUUID();
  const token = await new SignJWT({})
    .setProtectedHeader({ alg: "HS256" })
    .setSubject(userId)
    .setIssuer(issuer)
    .setIssuedAt()
    .setExpirationTime("30d")
    .sign(secret);
  return { token, userId };
}

export async function userOf(authorization: string | undefined): Promise<string> {
  const token = /^Bearer (\S+)$/.exec(authorization ?? "")?.[1];
  if (!token) throw new ApiError(401, "signed_out");
  try {
    if (config.supabaseUrl) {
      keys ??= createRemoteJWKSet(new URL("/auth/v1/.well-known/jwks.json", config.supabaseUrl));
      const { payload } = await jwtVerify(token, keys, {
        issuer: new URL("/auth/v1", config.supabaseUrl).href,
        audience: "authenticated",
      });
      return payload.sub!;
    }
    const { payload } = await jwtVerify(token, secret, { issuer, algorithms: ["HS256"] });
    return payload.sub!;
  } catch {
    throw new ApiError(401, "signed_out");
  }
}
