import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // A self-contained server for the image, see ./Dockerfile. The scaffold's
  // Tailwind loader is gone: nothing here uses it, the widgets style
  // themselves, and one of its optional packages is fetched from a bare URL.
  output: "standalone",
  cacheComponents: true,
  partialPrefetching: true,
};

export default nextConfig;
