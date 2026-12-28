import type { Metadata } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import "./globals.css";
import type { ReactNode } from "react";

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
      <body className="min-h-full flex flex-col">
        <div className="flex flex-col flex-1 items-center justify-center bg-zinc-50 font-sans dark:bg-black">
          <main className="flex flex-1 w-full max-w-3xl flex-col items-center justify-between py-32 px-16 bg-white dark:bg-black sm:items-start">
            {children}
          </main>
          <footer className="flex flex-col items-center justify-center py-4 bg-zinc-50 dark:bg-black">
            <p className="text-sm text-zinc-500 dark:text-zinc-400">
              &copy; {currentYear} Venkat Avinash Karra. All rights reserved.
            </p>
          </footer>
        </div>
      </body>
    </html>
  );
}
