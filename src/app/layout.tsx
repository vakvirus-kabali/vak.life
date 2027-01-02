import type { Metadata } from "next";
import "./globals.css";
import type { ReactNode } from "react";
import { NavLinks } from "./ui/nav-links";

export const metadata: Metadata = {
  title: "Venkat Avinash Karra",
  description: "Personal website of Venkat Avinash Karra",
};

const currentYear = new Date().getFullYear();

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>
        <header>
          <div>VAK.life</div>
          <NavLinks />
        </header>
        <main className="flex flex-col justify-between p-24">{children}</main>
        <footer>
          <p>&copy; {currentYear} Venkat Avinash Karra. All rights reserved.</p>
        </footer>
      </body>
    </html>
  );
}
