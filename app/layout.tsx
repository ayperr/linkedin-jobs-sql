import type { Metadata } from "next";
import Link from "next/link";
import { Schibsted_Grotesk, JetBrains_Mono } from "next/font/google";
import "./globals.css";

const sans = Schibsted_Grotesk({ subsets: ["latin"], variable: "--font-sans", display: "swap" });
const mono = JetBrains_Mono({ subsets: ["latin"], variable: "--font-mono", display: "swap" });

export const metadata: Metadata = {
  title: "Harbor Talent Partners: job market dashboards",
  description: "Pay benchmarks and applicant response from 123,849 LinkedIn postings (2023-24), live on PostgreSQL.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${sans.variable} ${mono.variable}`}>
      <body>
        <header className="topbar">
          <div className="topbar-in">
            <Link href="/" className="brand" prefetch={false}>Harbor Talent Partners</Link>
            <nav aria-label="Dashboards">
              <Link href="/" prefetch={false}>Market dashboard</Link>
              <Link href="/hiring" prefetch={false}>Hiring outcomes <span className="tag">sample data</span></Link>
              <Link href="/data" prefetch={false}>Data quality</Link>
            </nav>
          </div>
        </header>
        {children}
      </body>
    </html>
  );
}
