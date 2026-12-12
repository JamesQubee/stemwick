// Who is asking. With Supabase configured the app signs in anonymously there and sends its JWT;
// without it, the server issues its own guest token. Either way a guest only ever sees guest data.
import { createRemoteJWKSet, errors, jwtVerify, SignJWT } from "jose";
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

/** The token itself is at fault, not our way of checking it. */
const faulty = [
  errors.JWTExpired,
  errors.JWTClaimValidationFailed,
  errors.JWTInvalid,
  errors.JWSInvalid,
  errors.JWSSignatureVerificationFailed,
  errors.JWKSNoMatchingKey,
  errors.JOSEAlgNotAllowed,
  errors.JOSENotSupported,
];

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
  } catch (error) {
    if (faulty.some((type) => error instanceof type)) throw new ApiError(401, "signed_out");
    // Supabase's keys could not be fetched. A 401 here would make the app give up a good session.
    console.error("auth:", (error as Error).message);
    throw new ApiError(503, "try_again");
  }
}
