import React from 'react';

interface CardProps extends React.HTMLAttributes<HTMLDivElement> {
  children: React.ReactNode;
  className?: string;
}

export const Card: React.FC<CardProps> = ({ children, className = '', ...props }) => {
  return (
    <div
      className={`rounded-xl border border-[var(--mf-border)] bg-[var(--mf-surface)] p-5 transition-colors duration-150 ${className}`}
      {...props}
    >
      {children}
    </div>
  );
};
