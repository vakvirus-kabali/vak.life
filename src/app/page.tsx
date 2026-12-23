export default function Home() {
  return (
    <div className="flex flex-col flex-1 items-center justify-center bg-zinc-50 font-sans dark:bg-black">
      <main className="flex flex-1 w-full max-w-3xl flex-col items-center justify-between py-32 px-16 bg-white dark:bg-black sm:items-start">
        <h1 className="text-4xl font-bold">VAK.life</h1>
        <h2 className="text-2xl font-semibold">Journey Begins(CICD)</h2>
        <a
          href="https://github.com/vakvirus-kabali/vak.life"
          target="_blank"
          rel="noopener noreferrer"
        >
          GITHUB REPO
        </a>
      </main>
    </div>
  );
}
