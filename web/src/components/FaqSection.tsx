"use client";

import React, { useState } from "react";

const FAQS = [
  {
    q: "What is Cadra?",
    a: "Cadra is a Uniswap v4 hook that lets curators manage liquidity on behalf of depositors — with a USDC bond at stake, an on-chain mandate they cannot override, and autonomous enforcement if the strategy breaks down.",
  },
  {
    q: "What is a curator?",
    a: "A curator is a liquidity manager who creates a vault, posts a USDC bond, declares a tick range mandate, and actively rebalances positions inside that range to earn fees for depositors.",
  },
  {
    q: "What is a follower?",
    a: "A follower deposits USDC into a curator's vault and earns yield from the curator's LP strategy. If the curator underperforms the benchmark, the bond pays the shortfall directly to followers.",
  },
  {
    q: "What is the bond for?",
    a: "The bond is the curator's skin in the game. Each epoch, if the vault's value falls below the Pace benchmark, the bond covers the difference and pays it to followers. The deficit carries forward — the curator cannot reset it.",
  },
  {
    q: "What is the Pace benchmark?",
    a: "The Pace is what a passive full-range LP would hold today — the vault's starting value repriced at the current pool price. It's the minimum bar a curator must beat.",
  },
  {
    q: "What happens if a curator's vault leaves the mandate range?",
    a: "The hook emits a BandLeft event. Reactive Network detects it cross-chain and delivers an enforce() callback within ~1 second — no keeper bot needed. If the vault's shortfall against the Pace exceeds the mandate's maxShortfallBps threshold, the curator is frozen and all funds are moved to a full-range safety position. If the shortfall is below the threshold, enforce() returns cleanly with no state change.",
  },
  {
    q: "Is my deposit safe?",
    a: "Deposits are protected by the curator's bond, the mandate (which prevents the curator from taking positions outside their declared range), and the TWAP-based anti-sandwich deposit locking. No custody risk — funds stay in the Uniswap v4 PoolManager at all times.",
  },
  {
    q: "What is USDC used for?",
    a: "USDC is the bond currency and the primary deposit token (token0 in the pool). Curators post USDC bonds before depositors can enter, and bond payouts to depositors are made in USDC.",
  },
  {
    q: "How do I withdraw?",
    a: "Queue a withdrawal from the follower dashboard. At the next epoch settlement, your pro-rata share of both token0 (USDC) and token1 is released from idle balances.",
  },
  {
    q: "What does the Reactive contract do?",
    a: "CadraReactive.sol lives on Reactive Lasna and watches Unichain Sepolia for two events: BandLeft (tick left the mandate range) and EpochReady (epoch is due for settlement). When either fires, Reactive automatically delivers enforce() or settle() to the hook on Unichain — no human trigger, no keeper bot.",
  },
  {
    q: "Why use Reactive Network instead of a keeper bot?",
    a: "A keeper bot must be running 24/7, funded for gas, and given a profit incentive to act. If it goes down, enforcement stops. Reactive Network is a chain — the subscription is on-chain and enforcement fires as reliably as a block confirmation. There is no single point of failure.",
  },
  {
    q: "Does Cadra use any off-chain infrastructure?",
    a: "Band-breach enforcement is fully autonomous via Reactive Network — no keeper needed. Epoch settlement requires a permissionless signalEpochReady() call that anyone can make; epochAlarm.ts is provided as a convenience script. The only persistent off-chain component is Filebase/IPFS for vault metadata.",
  },
];

function FaqItem({ faq, isOpen, onToggle }: { faq: { q: string; a: string }; isOpen: boolean; onToggle: () => void }) {
  return (
    <div className="py-5">
      <button
        onClick={onToggle}
        className="w-full flex items-center justify-between gap-4 text-left cursor-pointer group"
      >
        <span className="text-[15px] font-semibold text-neutral-900 group-hover:text-neutral-950 transition-colors">
          {faq.q}
        </span>
        <svg
          className={`w-4 h-4 shrink-0 text-neutral-400 transition-transform duration-300 ${
            isOpen ? "rotate-180 text-neutral-700" : ""
          }`}
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
          strokeWidth={2}
        >
          <path strokeLinecap="round" strokeLinejoin="round" d="M19 9l-7 7-7-7" />
        </svg>
      </button>
      <div
        style={{
          display: "grid",
          gridTemplateRows: isOpen ? "1fr" : "0fr",
          transition: "grid-template-rows 300ms ease",
        }}
      >
        <div style={{ overflow: "hidden" }}>
          <p className="mt-3 text-[14px] text-neutral-500 leading-relaxed">
            {faq.a}
          </p>
        </div>
      </div>
    </div>
  );
}

export function FaqSection() {
  const [open, setOpen] = useState<number | null>(null);

  return (
    <div className="divide-y divide-neutral-100">
      {FAQS.map((faq, i) => (
        <FaqItem
          key={i}
          faq={faq}
          isOpen={open === i}
          onToggle={() => setOpen(open === i ? null : i)}
        />
      ))}
    </div>
  );
}
