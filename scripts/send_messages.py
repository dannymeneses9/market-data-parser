"""Send example ITCH 5.0 messages to the parser on the Basys 3 over USB-UART.

Usage:
    python send_messages.py COM4         send the demo messages, one per Enter
    python send_messages.py --dry-run    print the bytes without a board

Needs pyserial: python -m pip install pyserial
"""
import argparse

BAUD = 115200


def number(value, size):
    """A number as big-endian bytes (most significant byte first)."""
    return value.to_bytes(size, "big")


def header(msg_type, order_ref, seconds):
    """Bytes 0-18, the same layout in all four message types."""
    return (
        msg_type.encode("ascii")
        + number(13, 2)                       # stock locate
        + number(0, 2)                        # tracking number
        + number(seconds * 1_000_000_000, 6)  # nanoseconds after midnight
        + number(order_ref, 8)
    )


def add(order_ref, side, shares, stock, price, seconds=34200):
    """price is in units of $0.0001, so $150.25 is 1502500."""
    return (
        header("A", order_ref, seconds)
        + side.encode("ascii")
        + number(shares, 4)
        + stock.ljust(8).encode("ascii")
        + number(price, 4)
    )


def execute(order_ref, shares, match_number, seconds=34200):
    return header("E", order_ref, seconds) + number(shares, 4) + number(match_number, 8)


def cancel(order_ref, shares, seconds=34200):
    return header("X", order_ref, seconds) + number(shares, 4)


def delete(order_ref, seconds=34200):
    return header("D", order_ref, seconds)


def frame(message):
    """Put the 2-byte length in front of a message."""
    return number(len(message), 2) + message


# (description, message, what the board should show)
DEMO = [
    ("Add: buy 100 AAPL at $150.25", add(74321, "B", 100, "AAPL", 1502500), "150.2, LEDs 01000001 (A)"),
    ("Add: sell 250 MSFT at $410.05", add(74322, "S", 250, "MSFT", 4100500), "410.0, LEDs 01000001 (A)"),
    ("Execute: 100 shares of order 74321", execute(74321, 100, 9001), "410.0, LEDs 01000101 (E)"),
    ("Cancel: 50 shares of order 74322", cancel(74322, 50), "410.0, LEDs 01011000 (X)"),
    ("Delete: order 74322", delete(74322), "410.0, LEDs 01000100 (D)"),
]


def main():
    parser = argparse.ArgumentParser(description="Send example ITCH messages to the Basys 3")
    parser.add_argument("port", nargs="?", help="serial port, for example COM4")
    parser.add_argument("--dry-run", action="store_true", help="print the bytes without sending them")
    args = parser.parse_args()

    if args.dry_run:
        for description, message, expected in DEMO:
            print(f"{description}\n  {frame(message).hex(' ').upper()}\n  Board shows: {expected}")
        return
    if args.port is None:
        parser.error("give a serial port such as COM4, or use --dry-run")

    import serial

    with serial.Serial(args.port, BAUD, timeout=1) as link:
        for description, message, expected in DEMO:
            input(f"Press Enter to send: {description}")
            link.write(frame(message))
            link.flush()
            print(f"  Board should show: {expected}")


if __name__ == "__main__":
    main()
