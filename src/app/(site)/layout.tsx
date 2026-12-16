import type { Metadata } from "next";
import { Bricolage_Grotesque, Instrument_Sans } from "next/font/google";
import { SiteFrame } from "@/components/SiteFrame";
import { getSiteUrl, SITE_NAME } from "@/lib/site";
import { getCompany, getSiteVisibility } from "@/lib/cms";
import "./globals.css";

// Display voice: Bricolage Grotesque. A characterful grotesque with real weight
// range, used from solid (600) to bold (800) so headlines can pair a calm line
// with a heavy one. The optical-size axis tightens it automatically at large
// sizes.
const bricolage = Bricolage_Grotesque({
  subsets: ["latin"],
  weight: "variable",
  axes: ["opsz"],
  variable: "--font-bricolage",
  display: "swap",
});

// Body, UI and label voice: Instrument Sans. Clean and legible at small sizes,
// so labels no longer need a monospace face to feel technical.
const instrument = Instrument_Sans({
  subsets: ["latin"],
  weight: "variable",
  variable: "--font-instrument",
  display: "swap",
});

export const metadata: Metadata = {
  metadataBase: getSiteUrl(),
  title: {
    default: "KTK, Kaung Thu Kha | Industrial Packaging Manufacturer, Myanmar",
    template: "%s · KTK",
  },
  description:
    "Kaung Thu Kha Group Co., Ltd. is Myanmar's industrial packaging manufacturer. Cement sacks and PP woven bags produced on European STARLINGER lines since 2012, plus fillers, thread, bag-closing machinery, and bearings.",
  openGraph: {
    type: "website",
    siteName: SITE_NAME,
    title: "KTK | Industrial Packaging Manufacturer, Myanmar",
    description:
      "Cement sacks, PP woven bags, filler, thread, bag-closing machinery, and bearings from Kaung Thu Kha Group.",
    url: "/",
    images: [{ url: "/brand/og-ktk.jpg", width: 1200, height: 630, alt: "KTK circular weaving looms — Strength, woven in." }],
  },
  twitter: {
    card: "summary_large_image",
    title: "KTK | Industrial Packaging Manufacturer, Myanmar",
    description:
      "Cement sacks, PP woven bags, filler, thread, bag-closing machinery, and bearings from Kaung Thu Kha Group.",
    images: ["/brand/og-ktk.jpg"],
  },
  robots: { index: true, follow: true },
};

export default async function RootLayout({ children }: { children: React.ReactNode }) {
  const [visibility, company] = await Promise.all([getSiteVisibility(), getCompany()]);
  return (
    <html lang="en" className={`${bricolage.variable} ${instrument.variable}`} suppressHydrationWarning>
      <head>
        {/* Marks the page as scripted before first paint, so scroll reveals
            (components/Reveal.tsx) only hide content when they can show it. */}
        <script dangerouslySetInnerHTML={{ __html: "document.documentElement.classList.add('ktk-js')" }} />
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        <link
          href="https://fonts.googleapis.com/css2?family=Noto+Sans+Myanmar:wght@400;500;600;700&display=swap"
          rel="stylesheet"
        />
      </head>
      <body>
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{
            __html: JSON.stringify({
              "@context": "https://schema.org",
              "@type": "Organization",
              name: company.legalName,
              alternateName: company.short,
              url: getSiteUrl().toString(),
              logo: new URL("/brand/ktk-logo.png", getSiteUrl()).toString(),
              email: company.emails[0],
              telephone: company.phones[0],
              address: {
                "@type": "PostalAddress",
                streetAddress: company.hq.line1,
                addressLocality: "Yangon",
                addressCountry: "MM",
              },
            }).replace(/</g, "\\u003c"),
          }}
        />
        <SiteFrame visibility={visibility} company={company}>{children}</SiteFrame>
      </body>
    </html>
  );
}
