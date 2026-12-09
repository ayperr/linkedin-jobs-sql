/** @type {import('next').NextConfig} */
const nextConfig = {
  serverExternalPackages: ["pg"],
  outputFileTracingExcludes: { "*": ["db/data/**"] },
};
export default nextConfig;
