# Try SigmaOS's per-app wrappers (Ghostty on the software renderer) come
# before /usr/bin. SigmaOS's session takes PATH from this login shell.
case ":$PATH:" in
  *:/usr/lib/try-sigmaos/bin:*) ;;
  *) PATH="/usr/lib/try-sigmaos/bin:$PATH" ;;
esac
