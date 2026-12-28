import type { Metadata } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import "./globals.css";
import type { ReactNode } from "react";
import { NavLinks } from "./ui/nav-links";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

export const metadata: Metadata = {
  title: "Venkat Avinash Karra",
  description: "Personal website of Venkat Avinash Karra",
};

const currentYear = new Date().getFullYear();

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html
      lang="en"
      className={`${geistSans.variable} ${geistMono.variable} h-full antialiased`}
    >
      <body>
        <header>
          <div>VAK.life</div>
          <NavLinks />
        </header>
        <main>{children}</main>
        <footer>
          <p>&copy; {currentYear} Venkat Avinash Karra. All rights reserved.</p>
        </footer>
      </body>
    </html>
  );
}
