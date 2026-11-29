import React, { useEffect, useRef, useState } from 'react';
import './FlipDigit.css';

interface FlipDigitProps {
  value: string;
  compact?: boolean;
  animate?: boolean;
  className?: string;
}

export const FlipDigit: React.FC<FlipDigitProps> = ({
  value,
  compact = false,
  animate = true,
  className = '',
}) => {
  const [current, setCurrent] = useState(value);
  const [previous, setPrevious] = useState(value);
  const [flipping, setFlipping] = useState(false);
  const [flipKey, setFlipKey] = useState(0);

  const prevValueRef = useRef(value);
  const timeoutRef = useRef<number | null>(null);

  useEffect(() => {
    if (value === prevValueRef.current) return;

    const oldValue = prevValueRef.current;
    prevValueRef.current = value;

    if (timeoutRef.current !== null) {
      window.clearTimeout(timeoutRef.current);
      timeoutRef.current = null;
    }

    if (!animate) {
      setPrevious(value);
      setCurrent(value);
      setFlipping(false);
      return;
    }

    setPrevious(oldValue);
    setCurrent(value);
    setFlipping(true);
    setFlipKey((k) => k + 1);

    timeoutRef.current = window.setTimeout(() => {
      timeoutRef.current = null;
      setPrevious(value);
      setFlipping(false);
    }, 510);
  }, [value, animate]);

  // Clear pending timeout only on unmount
  useEffect(() => {
    return () => {
      if (timeoutRef.current !== null) {
        window.clearTimeout(timeoutRef.current);
      }
    };
  }, []);

  return (
    <div
      className={`flip-digit ${compact ? 'flip-digit--compact' : ''} ${className}`.trim()}
      aria-hidden="true"
    >
      {/* Static upper half (next value revealed when top flap drops) */}
      <div className="flip-half flip-half--top">
        <span>{current}</span>
      </div>

      {/* Static lower half (old value stays visible only during the flip, covered by opaque bottom flap) */}
      <div className="flip-half flip-half--bottom">
        <span>{flipping ? previous : current}</span>
      </div>

      {/* Animated folding flaps */}
      {flipping && (
        <React.Fragment key={flipKey}>
          <div className="flip-flap flip-flap--top">
            <span>{previous}</span>
          </div>
          <div className="flip-flap flip-flap--bottom">
            <span>{current}</span>
          </div>
        </React.Fragment>
      )}

      {/* Center mechanical split & hinge pins */}
      <div className="flip-hinge-line" />
      <div className="flip-pin flip-pin--left" />
      <div className="flip-pin flip-pin--right" />
    </div>
  );
};
