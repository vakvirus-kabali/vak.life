/** Provisional configuration values for VAK.life. */

export const VAK = {
  name: "VAK.life",
  tagline: "Design. Build. Thrive.",
  nav: [
    { label: "Home", href: "/" },
    { label: "About", href: "/about" },
    { label: "Services", href: "/services" },
    { label: "Contact", href: "/contact" },
  ] as const,
  social: {
    twitter: "https://twitter.com/vaklife",
    linkedin: "https://linkedin.com/company/vaklife",
    instagram: "https://instagram.com/vaklife",
  } as const,
  hero: {
    heading: "Your Brand Deserves to Stand Out",
    subtitle: "We craft strategies that turn visibility into growth.",
    ctaPrimary: { label: "Get Started", href: "/contact" },
    ctaSecondary: { label: "Learn More", href: "/about" },
  } as const,
} as const;
