import type { NextConfig } from "next";
import { withPayload } from "@payloadcms/next/withPayload";

const nextConfig: NextConfig = {
  // CMS uploads are served from this same site at /api/media/file/…, and the
  // site's built-in photography lives in /public, so no remote image hosts are
  // needed.
  // The old Vercel address now forwards everyone to the real site, so there is
  // only one place to browse and one place to edit. Temporary (307) on purpose:
  // easy to undo. Has no effect on ktk.com.mm.
  async redirects() {
    return [
      {
        source: "/:path*",
        has: [{ type: "host", value: "ktk-umber.vercel.app" }],
        destination: "https://ktk.com.mm/:path*",
        permanent: false,
      },
    ];
  },
  async headers() {
    return [
      {
        source: "/:path*",
        headers: [
          { key: "X-Content-Type-Options", value: "nosniff" },
          { key: "X-Frame-Options", value: "DENY" },
          { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
          { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
          { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
        ],
      },
    ];
  },
};

// Payload wraps the app config to mount the admin (/admin) and its API (/api).
export default withPayload(nextConfig, { devBundleServerPackages: false });
