/*
 * Copyright (C) 2026 GNOME Calculator contributors
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
 */

public class LatexConverter : Object
{
    private const int MAX_RECURSION_DEPTH = 32;
    internal const int64 MAX_SERIES_ITERATIONS = 1000;

    public static bool is_latex (string input)
    {
        if (input.contains ("\\") ||
            input.contains ("$$") ||
            input.contains ("^{") ||
            input.contains ("_{") ||
            input.contains ("{,}"))
            return true;

        var trimmed = input.strip ();
        if (trimmed.length >= 3 && trimmed.has_prefix ("$") && trimmed.has_suffix ("$"))
            return true;

        return false;
    }

    public static string convert (string input, int depth = 0)
    {
        if (depth > MAX_RECURSION_DEPTH || !is_latex (input))
            return input;

        var preprocessed = preprocess (input);
        var translator = new LatexTranslator (preprocessed, depth);
        return translator.translate ();
    }

    private static string preprocess (string input)
    {
        var s = input.strip ();
        bool changed = true;
        while (changed)
        {
            changed = false;
            if (s.length >= 4 && s.has_prefix ("$$") && s.has_suffix ("$$"))
            {
                s = s.substring (2, s.length - 4).strip ();
                changed = true;
            }
            else if (s.length >= 3 && s.has_prefix ("$") && s.has_suffix ("$"))
            {
                s = s.substring (1, s.length - 2).strip ();
                changed = true;
            }
            else if (s.length >= 4 && s.has_prefix ("\\[") && s.has_suffix ("\\]"))
            {
                s = s.substring (2, s.length - 4).strip ();
                changed = true;
            }
            else if (s.length >= 4 && s.has_prefix ("\\(") && s.has_suffix ("\\)"))
            {
                s = s.substring (2, s.length - 4).strip ();
                changed = true;
            }
        }

        string[] envs = {
            "equation*", "equation",
            "align*", "align",
            "gather*", "gather",
            "displaymath", "math"
        };
        foreach (var env in envs)
        {
            var begin_tag = "\\begin{" + env + "}";
            var end_tag = "\\end{" + env + "}";
            s = s.replace (begin_tag, " ").replace (end_tag, " ");
        }

        s = s.replace ("{,}", ".");
        return s.strip ();
    }
}

private class LatexTranslator : Object
{
    private string src;
    private int pos;
    private int depth;

    public LatexTranslator (string src, int depth)
    {
        this.src = src;
        this.pos = 0;
        this.depth = depth;
    }

    private bool at_end ()
    {
        return pos >= src.length;
    }

    private unichar peek_char ()
    {
        if (at_end ())
            return 0;
        int tmp = pos;
        unichar c;
        if (src.get_next_char (ref tmp, out c))
            return c;
        return 0;
    }

    private unichar next_char ()
    {
        if (at_end ())
            return 0;
        unichar c;
        if (src.get_next_char (ref pos, out c))
            return c;
        return 0;
    }

    private void skip_whitespace ()
    {
        while (!at_end ())
        {
            var c = peek_char ();
            if (c == ' ' || c == '\t' || c == '\n' || c == '\r')
                next_char ();
            else
                break;
        }
    }

    private bool starts_with_at (string prefix)
    {
        if (pos + prefix.length > src.length)
            return false;
        return src.substring (pos, prefix.length) == prefix;
    }

    private bool is_ascii_letter (unichar c)
    {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
    }

    private bool is_ascii_digit (unichar c)
    {
        return c >= '0' && c <= '9';
    }

    private string read_command_name ()
    {
        int start = pos;
        if (at_end ())
            return "";
        var first = peek_char ();
        if (!is_ascii_letter (first))
        {
            next_char ();
            return src.substring (start, pos - start);
        }
        while (!at_end () && is_ascii_letter (peek_char ()))
            next_char ();
        return src.substring (start, pos - start);
    }

    private string read_delimited (unichar open_ch, unichar close_ch)
    {
        if (peek_char () != open_ch)
            return "";
        next_char ();
        int start = pos;
        int brace_depth = 1;
        while (!at_end ())
        {
            var c = peek_char ();
            if (c == '\\')
            {
                next_char ();
                if (!at_end ())
                {
                    if (is_ascii_letter (peek_char ()))
                        read_command_name ();
                    else
                        next_char ();
                }
                continue;
            }
            if (c == open_ch)
            {
                brace_depth++;
                next_char ();
            }
            else if (c == close_ch)
            {
                brace_depth--;
                if (brace_depth == 0)
                {
                    int end = pos;
                    next_char ();
                    return src.substring (start, end - start);
                }
                next_char ();
            }
            else
            {
                next_char ();
            }
        }
        return src.substring (start, pos - start);
    }

    private string read_braced ()
    {
        return read_delimited ('{', '}');
    }

    private string read_arg ()
    {
        skip_whitespace ();
        if (at_end ())
            return "";
        var c = peek_char ();
        if (c == '{')
            return read_braced ();
        if (c == '\\')
        {
            int cmd_start = pos;
            next_char ();
            var cmd = read_command_name ();
            if (cmd == "frac" || cmd == "dfrac" || cmd == "tfrac" || cmd == "cfrac" ||
                cmd == "binom" || cmd == "dbinom" || cmd == "tbinom")
            {
                read_arg ();
                read_arg ();
            }
            else if (cmd == "sqrt")
            {
                skip_whitespace ();
                if (peek_char () == '[')
                    read_delimited ('[', ']');
                read_arg ();
            }
            else if (cmd == "text" || cmd == "mathrm" || cmd == "mathbf" || cmd == "mathit" ||
                     cmd == "textbf" || cmd == "textit" || cmd == "mathcal" || cmd == "mathbb" ||
                     cmd == "boxed" || cmd == "overline" || cmd == "underline" || cmd == "operatorname")
            {
                read_arg ();
            }
            return src.substring (cmd_start, pos - cmd_start);
        }
        int char_start = pos;
        next_char ();
        return src.substring (char_start, pos - char_start);
    }

    private string read_func_arg (out bool had_parens)
    {
        had_parens = false;
        skip_whitespace ();
        if (starts_with_at ("\\left("))
        {
            pos += 5; // consume \left, leave '('
        }
        if (peek_char () == '(')
        {
            had_parens = true;
            var raw = read_delimited ('(', ')');
            // Strip trailing \right if it sat just before ')'
            if (raw.has_suffix ("\\right"))
                raw = raw.substring (0, raw.length - 6);
            return raw;
        }
        if (peek_char () == '{')
        {
            return read_braced ();
        }
        // Single atom: number or \command or single char
        int start = pos;
        var c = peek_char ();
        if (c == '\\')
            return read_arg ();
        if (is_ascii_digit (c) || c == '.' || c == '-')
        {
            if (c == '-')
                next_char ();
            while (!at_end () && (is_ascii_digit (peek_char ()) || peek_char () == '.'))
                next_char ();
            return src.substring (start, pos - start);
        }
        return read_arg ();
    }

    private string convert_sub (string sub)
    {
        if (sub == "")
            return "";
        var t = new LatexTranslator (sub, depth + 1);
        return t.translate ();
    }

    private string? try_read_power_after_func ()
    {
        int saved = pos;
        skip_whitespace ();
        if (peek_char () != '^')
        {
            pos = saved;
            return null;
        }
        next_char ();
        return read_arg ();
    }

    private bool is_inverse_exponent (string exp_raw)
    {
        var trimmed = exp_raw.strip ();
        return trimmed == "-1" || trimmed == "−1";
    }

    private void emit_greek (StringBuilder sb, string greek)
    {
        if (sb.len > 0)
        {
            var prev = sb.str[sb.len - 1];
            if ((prev >= 'a' && prev <= 'z') || (prev >= 'A' && prev <= 'Z'))
                sb.append_c (' ');
        }
        sb.append (greek);
        if (!at_end () && is_ascii_letter (peek_char ()))
            sb.append_c (' ');
    }

    private string convert_multiarg_list (string raw_args)
    {
        var parts = new GLib.GenericArray<string> ();
        int start = 0;
        int pdepth = 0;
        int bdepth = 0;
        int i = 0;
        while (i < raw_args.length)
        {
            var ch = raw_args[i];
            if (ch == '\\')
            {
                i += 2;
                continue;
            }
            if (ch == '(') pdepth++;
            else if (ch == ')' && pdepth > 0) pdepth--;
            else if (ch == '{') bdepth++;
            else if (ch == '}' && bdepth > 0) bdepth--;
            else if ((ch == ',' || ch == ';') && pdepth == 0 && bdepth == 0)
            {
                parts.add (convert_sub (raw_args.substring (start, i - start).strip ()));
                start = i + 1;
            }
            i++;
        }
        parts.add (convert_sub (raw_args.substring (start).strip ()));

        var joined = new StringBuilder ();
        for (int k = 0; k < parts.length; k++)
        {
            if (k > 0)
                joined.append ("; ");
            joined.append (parts[k]);
        }
        return joined.str;
    }

    private string handle_function_cmd (string func_name, string? inv_name, string? recip_target)
    {
        var power_raw = try_read_power_after_func ();

        if (power_raw != null && is_inverse_exponent (power_raw))
        {
            if (inv_name != null)
                return inv_name;
            if (recip_target != null)
            {
                bool had_parens;
                var arg = read_func_arg (out had_parens);
                var inner = convert_sub (arg);
                // inverse of reciprocal: e.g. cot^-1(x) = atan(1/(x))
                if (recip_target == "tan") return "atan(1/(" + inner + "))";
                if (recip_target == "cos") return "acos(1/(" + inner + "))";
                if (recip_target == "sin") return "asin(1/(" + inner + "))";
                if (recip_target == "tanh") return "atanh(1/(" + inner + "))";
                if (recip_target == "cosh") return "acosh(1/(" + inner + "))";
                if (recip_target == "sinh") return "asinh(1/(" + inner + "))";
            }
        }

        if (power_raw != null)
        {
            bool had_parens;
            var arg = read_func_arg (out had_parens);
            var inner = convert_sub (arg);
            var p = convert_sub (power_raw);
            if (recip_target != null)
                return "((1/" + recip_target + "(" + inner + ")))^(" + p + ")";
            return "(" + func_name + "(" + inner + "))^(" + p + ")";
        }

        if (recip_target != null)
        {
            bool had_parens;
            var arg = read_func_arg (out had_parens);
            var inner = convert_sub (arg);
            return "(1/" + recip_target + "(" + inner + "))";
        }

        if (func_name == "gcd" || func_name == "lcm" || func_name == "min" || func_name == "max")
        {
            int saved = pos;
            skip_whitespace ();
            if (starts_with_at ("\\left("))
                pos += 5;
            if (peek_char () == '(')
            {
                var raw = read_delimited ('(', ')');
                if (raw.has_suffix ("\\right"))
                    raw = raw.substring (0, raw.length - 6);
                return func_name + "(" + convert_multiarg_list (raw) + ")";
            }
            pos = saved;
        }

        return func_name;
    }

    private int find_top_level_choose (string inner)
    {
        int bdepth = 0;
        int pdepth = 0;
        int i = 0;
        while (i < inner.length)
        {
            if (inner[i] == '\\')
            {
                if (bdepth == 0 && pdepth == 0 && i + 7 <= inner.length && inner.substring (i, 7) == "\\choose")
                {
                    bool end_ok = (i + 7 == inner.length) || !((inner[i + 7] >= 'a' && inner[i + 7] <= 'z') || (inner[i + 7] >= 'A' && inner[i + 7] <= 'Z'));
                    if (end_ok)
                        return i;
                }
                i++;
                while (i < inner.length && ((inner[i] >= 'a' && inner[i] <= 'z') || (inner[i] >= 'A' && inner[i] <= 'Z')))
                    i++;
                if (i < inner.length)
                    i++;
                continue;
            }
            if (inner[i] == '{') bdepth++;
            else if (inner[i] == '}' && bdepth > 0) bdepth--;
            else if (inner[i] == '(') pdepth++;
            else if (inner[i] == ')' && pdepth > 0) pdepth--;
            i++;
        }
        return -1;
    }

    private bool eval_integer_bound (string expr, out int64 val)
    {
        val = 0;
        var converted = LatexConverter.convert (expr, depth + 1);
        var eq = new Equation (converted);
        eq.base = 10;
        eq.wordlen = 64;
        eq.angle_units = AngleUnit.RADIANS;
        ErrorCode err;
        uint rep_base;
        var res = eq.parse (out rep_base, out err);
        if (res == null || err != ErrorCode.NONE || !res.is_integer ())
            return false;
        val = res.to_integer ();
        return true;
    }

    private bool eval_double_bound (string expr, out double val)
    {
        val = 0.0;
        var converted = LatexConverter.convert (expr, depth + 1);
        var eq = new Equation (converted);
        eq.base = 10;
        eq.wordlen = 64;
        eq.angle_units = AngleUnit.RADIANS;
        ErrorCode err;
        uint rep_base;
        var res = eq.parse (out rep_base, out err);
        if (res == null || err != ErrorCode.NONE)
            return false;
        val = res.to_double ();
        return val.is_finite () && !val.is_nan ();
    }

    private string read_integral_body (out string var_name)
    {
        var_name = "";
        skip_whitespace ();
        int body_start = pos;
        int bdepth = 0;
        int pdepth = 0;

        while (!at_end ())
        {
            var c = peek_char ();
            if (bdepth == 0 && pdepth == 0)
            {
                if (starts_with_at ("\\mathrm{d}") || starts_with_at ("\\text{d}"))
                {
                    int match_start = pos;
                    int prefix_len = starts_with_at ("\\mathrm{d}") ? 10 : 8;
                    int scan = pos + prefix_len;
                    while (scan < src.length && (src[scan] == ' ' || src[scan] == '\t'))
                        scan++;
                    if (scan < src.length && ((src[scan] >= 'a' && src[scan] <= 'z') || (src[scan] >= 'A' && src[scan] <= 'Z')))
                    {
                        bool next_is_letter = (scan + 1 < src.length) && ((src[scan + 1] >= 'a' && src[scan + 1] <= 'z') || (src[scan + 1] >= 'A' && src[scan + 1] <= 'Z'));
                        if (!next_is_letter)
                        {
                            var_name = src.substring (scan, 1);
                            pos = scan + 1;
                            return strip_integrand_trailing_sep (src.substring (body_start, match_start - body_start));
                        }
                    }
                }
                else if (c == 'd' && pos > body_start)
                {
                    char prev = src[pos - 1];
                    bool prev_is_letter = (prev >= 'a' && prev <= 'z') || (prev >= 'A' && prev <= 'Z');
                    if (!prev_is_letter)
                    {
                        int match_start = pos;
                        int scan = pos + 1;
                        if (scan < src.length && (src[scan] == ' ' || src[scan] == '\t'))
                            scan++;
                        if (scan < src.length && ((src[scan] >= 'a' && src[scan] <= 'z') || (src[scan] >= 'A' && src[scan] <= 'Z')))
                        {
                            bool next_is_alnum = (scan + 1 < src.length) &&
                                ((src[scan + 1] >= 'a' && src[scan + 1] <= 'z') ||
                                 (src[scan + 1] >= 'A' && src[scan + 1] <= 'Z') ||
                                 (src[scan + 1] >= '0' && src[scan + 1] <= '9') ||
                                 src[scan + 1] == '_');
                            if (!next_is_alnum)
                            {
                                var_name = src.substring (scan, 1);
                                pos = scan + 1;
                                return strip_integrand_trailing_sep (src.substring (body_start, match_start - body_start));
                            }
                        }
                    }
                }
            }

            if (c == '\\')
            {
                next_char ();
                if (!at_end ())
                {
                    if (is_ascii_letter (peek_char ()))
                        read_command_name ();
                    else
                        next_char ();
                }
                continue;
            }

            next_char ();
            if (c == '{') bdepth++;
            else if (c == '}' && bdepth > 0) bdepth--;
            else if (c == '(') pdepth++;
            else if (c == ')' && pdepth > 0) pdepth--;
        }
        return "";
    }

    private string strip_integrand_trailing_sep (string raw)
    {
        var s = raw.strip ();
        string[] suffixes = { "\\,", "\\;", "\\:", "\\!", "\\ ", "\\cdot", "\\times", "*" };
        bool changed = true;
        while (changed)
        {
            changed = false;
            foreach (var suf in suffixes)
            {
                if (s.has_suffix (suf))
                {
                    s = s.substring (0, s.length - suf.length).strip ();
                    changed = true;
                }
            }
        }
        return s;
    }

    private string handle_integral ()
    {
        skip_whitespace ();
        if (starts_with_at ("\\limits"))
            pos += 7;
        else if (starts_with_at ("\\nolimits"))
            pos += 9;

        string? sub_raw = null;
        string? sup_raw = null;
        for (int pass = 0; pass < 2; pass++)
        {
            skip_whitespace ();
            if (peek_char () == '_' && sub_raw == null)
            {
                next_char ();
                sub_raw = read_arg ();
            }
            else if (peek_char () == '^' && sup_raw == null)
            {
                next_char ();
                sup_raw = read_arg ();
            }
        }

        if (sub_raw == null || sup_raw == null)
            return "int";

        double a = 0.0, b = 0.0;
        if (!eval_double_bound (sub_raw, out a) || !eval_double_bound (sup_raw, out b))
            return "NaN";

        string var_name;
        var integrand_raw = read_integral_body (out var_name);
        if (var_name == "" || integrand_raw == "")
            return "NaN";

        if (Math.fabs (a - b) == 0.0)
            return "0";

        double sign = 1.0;
        if (a > b)
        {
            double tmp = a;
            a = b;
            b = tmp;
            sign = -1.0;
        }

        var converted_integrand = LatexConverter.convert (integrand_raw, depth + 1);
        var eq = new IntegralEquation (converted_integrand, var_name);
        eq.base = 10;
        eq.wordlen = 64;
        eq.angle_units = AngleUnit.RADIANS;

        const int N = 400;
        double h = (b - a) / N;
        double sum = 0.0;
        for (int k = 0; k <= N; k++)
        {
            double x = a + k * h;
            double fx;
            if (!eq.eval_at (x, out fx))
                return "NaN";
            double weight = (k == 0 || k == N) ? 1.0 : ((k % 2 == 1) ? 4.0 : 2.0);
            sum += weight * fx;
        }

        double total = sign * sum * h / 3.0;
        if (Math.fabs (total) < 1e-14)
            total = 0.0;

        var ser = new Serializer (DisplayFormat.AUTOMATIC, 10, 12);
        ser.set_radix ('.');
        ser.set_show_thousands_separators (false);
        return ser.to_string (new Number.double (total));
    }

    private string read_series_body ()
    {
        skip_whitespace ();
        if (at_end ())
            return "";
        if (peek_char () == '{')
            return read_braced ();

        int start = pos;
        int bdepth = 0;
        int pdepth = 0;
        bool has_token = false;
        bool prev_was_op = true;
        while (!at_end ())
        {
            var c = peek_char ();
            if (bdepth == 0 && pdepth == 0 && has_token && !prev_was_op)
            {
                if (c == '+' || c == '-' || c == '−' || c == ',' || c == ';' || c == ')' || c == ']' || c == '}' || c == '=')
                    break;
            }
            if (c == '\\')
            {
                next_char ();
                var cmd = read_command_name ();
                if (cmd == "frac" || cmd == "dfrac" || cmd == "tfrac" || cmd == "cfrac" ||
                    cmd == "binom" || cmd == "dbinom" || cmd == "tbinom")
                {
                    read_arg ();
                    read_arg ();
                    prev_was_op = false;
                }
                else if (cmd == "sqrt")
                {
                    skip_whitespace ();
                    if (peek_char () == '[')
                        read_delimited ('[', ']');
                    read_arg ();
                    prev_was_op = false;
                }
                else if (cmd == "cdot" || cmd == "times" || cmd == "div" || cmd == "ast")
                {
                    prev_was_op = true;
                }
                else
                {
                    prev_was_op = false;
                }
                has_token = true;
                continue;
            }
            next_char ();
            if (c == '{') bdepth++;
            else if (c == '}' && bdepth > 0) bdepth--;
            else if (c == '(') pdepth++;
            else if (c == ')' && pdepth > 0) pdepth--;

            if (c == ' ' || c == '\t')
                continue;
            if (c == '^' || c == '_' || c == '*' || c == '/' || c == '×' || c == '÷' || c == '+' || c == '-' || c == '−')
                prev_was_op = true;
            else
                prev_was_op = false;
            has_token = true;
        }
        return src.substring (start, pos - start).strip ();
    }

    private string substitute_var (string body, string var_name, int64 val)
    {
        var sb = new StringBuilder ();
        string val_str = val < 0 ? "(−" + (-val).to_string () + ")" : "(" + val.to_string () + ")";
        int i = 0;
        while (i < body.length)
        {
            if (body[i] == '\\')
            {
                sb.append_c ('\\');
                i++;
                while (i < body.length && ((body[i] >= 'a' && body[i] <= 'z') || (body[i] >= 'A' && body[i] <= 'Z')))
                {
                    sb.append_c (body[i]);
                    i++;
                }
                continue;
            }
            if (i + var_name.length <= body.length && body.substring (i, var_name.length) == var_name)
            {
                bool left_ok = (i == 0) || !((body[i - 1] >= 'a' && body[i - 1] <= 'z') || (body[i - 1] >= 'A' && body[i - 1] <= 'Z') || body[i - 1] == '_');
                int after = i + var_name.length;
                bool right_ok = (after == body.length) || !((body[after] >= 'a' && body[after] <= 'z') || (body[after] >= 'A' && body[after] <= 'Z') || (body[after] >= '0' && body[after] <= '9') || body[after] == '_');
                if (left_ok && right_ok)
                {
                    sb.append (val_str);
                    i += var_name.length;
                    continue;
                }
            }
            sb.append_c (body[i]);
            i++;
        }
        return sb.str;
    }

    private string handle_series (bool is_sum)
    {
        skip_whitespace ();
        if (starts_with_at ("\\limits"))
            pos += 7;
        else if (starts_with_at ("\\nolimits"))
            pos += 9;

        string? sub_raw = null;
        string? sup_raw = null;
        for (int pass = 0; pass < 2; pass++)
        {
            skip_whitespace ();
            if (peek_char () == '_' && sub_raw == null)
            {
                next_char ();
                sub_raw = read_arg ();
            }
            else if (peek_char () == '^' && sup_raw == null)
            {
                next_char ();
                sup_raw = read_arg ();
            }
        }

        if (sub_raw == null || sup_raw == null)
            return "";

        int eq_idx = sub_raw.index_of_char ('=');
        if (eq_idx < 0)
            return "";

        var var_name = sub_raw.substring (0, eq_idx).strip ();
        var start_expr = sub_raw.substring (eq_idx + 1).strip ();
        if (var_name == "")
            return "";

        int64 start_val = 0, end_val = 0;
        if (!eval_integer_bound (start_expr, out start_val) || !eval_integer_bound (sup_raw, out end_val))
            return "";

        var body = read_series_body ();
        if (end_val < start_val)
            return is_sum ? "0" : "1";

        if (end_val - start_val + 1 > LatexConverter.MAX_SERIES_ITERATIONS)
            return "NaN";

        var sb = new StringBuilder ("(");
        string op = is_sum ? "+" : "×";
        for (int64 k = start_val; k <= end_val; k++)
        {
            if (k > start_val)
                sb.append (op);
            var term_raw = substitute_var (body, var_name, k);
            sb.append (convert_sub (term_raw));
        }
        sb.append (")");
        return sb.str;
    }

    public string translate ()
    {
        var sb = new StringBuilder ();
        while (!at_end ())
        {
            var c = peek_char ();

            if (c == '\\')
            {
                next_char ();
                if (at_end ())
                    break;
                var cmd = read_command_name ();

                if (cmd == "\\" || cmd == "," || cmd == ";" || cmd == ":" || cmd == "!" || cmd == " ")
                {
                    sb.append_c (' ');
                }
                else if (cmd == "%" || cmd == "$")
                {
                    sb.append (cmd);
                }
                else if (cmd == "{" || cmd == "}")
                {
                    sb.append (cmd == "{" ? "(" : ")");
                }
                else if (cmd == "|")
                {
                    sb.append_c ('|');
                }
                else if (cmd == "frac" || cmd == "dfrac" || cmd == "tfrac" || cmd == "cfrac")
                {
                    var num = convert_sub (read_arg ());
                    var den = convert_sub (read_arg ());
                    sb.append ("((").append (num).append (")/(").append (den).append ("))");
                }
                else if (cmd == "sqrt")
                {
                    skip_whitespace ();
                    string? root_idx = null;
                    if (peek_char () == '[')
                        root_idx = read_delimited ('[', ']').strip ();
                    var rad = convert_sub (read_arg ());
                    if (root_idx == null || root_idx == "2")
                        sb.append ("√(").append (rad).append (")");
                    else if (root_idx == "3")
                        sb.append ("∛(").append (rad).append (")");
                    else if (root_idx == "4")
                        sb.append ("∜(").append (rad).append (")");
                    else
                        sb.append ("((").append (rad).append (")^(1/(").append (convert_sub (root_idx)).append (")))");
                }
                else if (cmd == "binom" || cmd == "dbinom" || cmd == "tbinom")
                {
                    var n = convert_sub (read_arg ());
                    var k = convert_sub (read_arg ());
                    sb.append ("ncr((").append (n).append ("); (").append (k).append ("))");
                }
                else if (cmd == "sum")
                {
                    sb.append (handle_series (true));
                }
                else if (cmd == "prod")
                {
                    sb.append (handle_series (false));
                }
                else if (cmd == "int")
                {
                    sb.append (handle_integral ());
                }
                else if (cmd == "log")
                {
                    skip_whitespace ();
                    if (peek_char () == '_')
                    {
                        next_char ();
                        var base_str = convert_sub (read_arg ());
                        bool had_parens;
                        var arg_str = convert_sub (read_func_arg (out had_parens));
                        sb.append ("log((").append (arg_str).append ("); (").append (base_str).append ("))");
                    }
                    else
                    {
                        sb.append ("log");
                    }
                }
                else if (cmd == "ln")
                {
                    sb.append ("ln");
                }
                else if (cmd == "lg")
                {
                    sb.append ("log");
                }
                else if (cmd == "exp")
                {
                    bool had_parens;
                    var arg = convert_sub (read_func_arg (out had_parens));
                    sb.append ("e^(").append (arg).append (")");
                }
                else if (cmd == "sin") sb.append (handle_function_cmd ("sin", "asin", null));
                else if (cmd == "cos") sb.append (handle_function_cmd ("cos", "acos", null));
                else if (cmd == "tan") sb.append (handle_function_cmd ("tan", "atan", null));
                else if (cmd == "sinh") sb.append (handle_function_cmd ("sinh", "asinh", null));
                else if (cmd == "cosh") sb.append (handle_function_cmd ("cosh", "acosh", null));
                else if (cmd == "tanh") sb.append (handle_function_cmd ("tanh", "atanh", null));
                else if (cmd == "arcsin") sb.append (handle_function_cmd ("asin", null, null));
                else if (cmd == "arccos") sb.append (handle_function_cmd ("acos", null, null));
                else if (cmd == "arctan") sb.append (handle_function_cmd ("atan", null, null));
                else if (cmd == "cot") sb.append (handle_function_cmd ("cot", null, "tan"));
                else if (cmd == "sec") sb.append (handle_function_cmd ("sec", null, "cos"));
                else if (cmd == "csc") sb.append (handle_function_cmd ("csc", null, "sin"));
                else if (cmd == "coth") sb.append (handle_function_cmd ("coth", null, "tanh"));
                else if (cmd == "sech") sb.append (handle_function_cmd ("sech", null, "cosh"));
                else if (cmd == "csch") sb.append (handle_function_cmd ("csch", null, "sinh"));
                else if (cmd == "abs") sb.append ("abs(").append (convert_sub (read_arg ())).append (")");
                else if (cmd == "floor") sb.append ("floor(").append (convert_sub (read_arg ())).append (")");
                else if (cmd == "ceil") sb.append ("ceil(").append (convert_sub (read_arg ())).append (")");
                else if (cmd == "round") sb.append ("round(").append (convert_sub (read_arg ())).append (")");
                else if (cmd == "gcd" || cmd == "lcm" || cmd == "min" || cmd == "max")
                {
                    sb.append (handle_function_cmd (cmd, null, null));
                }
                else if (cmd == "Re") sb.append ("re");
                else if (cmd == "Im") sb.append ("im");
                else if (cmd == "sgn") sb.append ("sgn");
                else if (cmd == "operatorname")
                {
                    var op_name = read_arg ().strip ();
                    if (op_name == "Re") op_name = "re";
                    else if (op_name == "Im") op_name = "im";
                    else if (op_name == "arsinh") op_name = "asinh";
                    else if (op_name == "arcosh") op_name = "acosh";
                    else if (op_name == "artanh") op_name = "atanh";
                    else if (op_name == "mod") { sb.append (" mod "); continue; }
                    if (op_name == "gcd" || op_name == "lcm" || op_name == "min" || op_name == "max")
                        sb.append (handle_function_cmd (op_name, null, null));
                    else
                        sb.append (op_name);
                }
                else if (cmd == "cdot" || cmd == "times" || cmd == "ast" || cmd == "star")
                {
                    sb.append ("×");
                }
                else if (cmd == "div" || cmd == "slash")
                {
                    sb.append ("÷");
                }
                else if (cmd == "bmod" || cmd == "mod")
                {
                    sb.append (" mod ");
                }
                else if (cmd == "pmod")
                {
                    sb.append (" mod (").append (convert_sub (read_arg ())).append (")");
                }
                else if (cmd == "lfloor") sb.append ("⌊");
                else if (cmd == "rfloor") sb.append ("⌋");
                else if (cmd == "lceil") sb.append ("⌈");
                else if (cmd == "rceil") sb.append ("⌉");
                else if (cmd == "lvert" || cmd == "rvert" || cmd == "vert" || cmd == "lVert" || cmd == "rVert") sb.append ("|");
                else if (cmd == "langle") sb.append ("(");
                else if (cmd == "rangle") sb.append (")");
                else if (cmd == "circ" || cmd == "deg") sb.append ("°");
                else if (cmd == "infty") sb.append ("∞");
                else if (cmd == "pi") emit_greek (sb, "π");
                else if (cmd == "tau") emit_greek (sb, "τ");
                else if (cmd == "alpha") emit_greek (sb, "α");
                else if (cmd == "beta") emit_greek (sb, "β");
                else if (cmd == "gamma") emit_greek (sb, "γ");
                else if (cmd == "delta") emit_greek (sb, "δ");
                else if (cmd == "epsilon" || cmd == "varepsilon") emit_greek (sb, "ε");
                else if (cmd == "zeta") emit_greek (sb, "ζ");
                else if (cmd == "eta") emit_greek (sb, "η");
                else if (cmd == "theta" || cmd == "vartheta") emit_greek (sb, "θ");
                else if (cmd == "iota") emit_greek (sb, "ι");
                else if (cmd == "kappa") emit_greek (sb, "κ");
                else if (cmd == "lambda") emit_greek (sb, "λ");
                else if (cmd == "mu") emit_greek (sb, "μ");
                else if (cmd == "nu") emit_greek (sb, "ν");
                else if (cmd == "xi") emit_greek (sb, "ξ");
                else if (cmd == "rho" || cmd == "varrho") emit_greek (sb, "ρ");
                else if (cmd == "sigma" || cmd == "varsigma") emit_greek (sb, "σ");
                else if (cmd == "upsilon") emit_greek (sb, "υ");
                else if (cmd == "phi" || cmd == "varphi") emit_greek (sb, "φ");
                else if (cmd == "chi") emit_greek (sb, "χ");
                else if (cmd == "psi") emit_greek (sb, "ψ");
                else if (cmd == "omega") emit_greek (sb, "ω");
                else if (cmd == "Gamma") emit_greek (sb, "Γ");
                else if (cmd == "Delta") emit_greek (sb, "Δ");
                else if (cmd == "Theta") emit_greek (sb, "Θ");
                else if (cmd == "Lambda") emit_greek (sb, "Λ");
                else if (cmd == "Sigma") emit_greek (sb, "Σ");
                else if (cmd == "Phi") emit_greek (sb, "Φ");
                else if (cmd == "Psi") emit_greek (sb, "Ψ");
                else if (cmd == "Omega") emit_greek (sb, "Ω");
                else if (cmd == "left" || cmd == "right" ||
                         cmd == "big" || cmd == "Big" || cmd == "bigg" || cmd == "Bigg" ||
                         cmd == "bigl" || cmd == "bigr" || cmd == "Bigl" || cmd == "Bigr" ||
                         cmd == "biggl" || cmd == "biggr" || cmd == "Biggl" || cmd == "Biggr" ||
                         cmd == "displaystyle" || cmd == "textstyle" || cmd == "scriptstyle" || cmd == "scriptscriptstyle" ||
                         cmd == "limits" || cmd == "nolimits" || cmd == "quad" || cmd == "qquad")
                {
                    if (cmd == "quad" || cmd == "qquad")
                        sb.append_c (' ');
                }
                else if (cmd == "hspace" || cmd == "phantom")
                {
                    read_arg ();
                    sb.append_c (' ');
                }
                else if (cmd == "text" || cmd == "mathrm" || cmd == "mathbf" || cmd == "mathit" ||
                         cmd == "textbf" || cmd == "textit" || cmd == "mathcal" || cmd == "mathbb" ||
                         cmd == "boxed" || cmd == "overline" || cmd == "underline")
                {
                    var inner = read_arg ().strip ();
                    if (inner == "e")
                        sb.append ("e");
                    else
                        sb.append (convert_sub (inner));
                }
                else
                {
                    sb.append (cmd);
                }
                continue;
            }

            if (c == '^')
            {
                next_char ();
                skip_whitespace ();
                if (peek_char () == '{')
                {
                    var exp_raw = read_braced ();
                    if (exp_raw.strip () == "\\circ")
                        sb.append ("°");
                    else
                        sb.append ("^(").append (convert_sub (exp_raw)).append (")");
                }
                else if (starts_with_at ("\\circ"))
                {
                    pos += 5;
                    sb.append ("°");
                }
                else
                {
                    sb.append_c ('^');
                }
                continue;
            }

            if (c == '{')
            {
                var inner = read_braced ();
                int choose_pos = find_top_level_choose (inner);
                if (choose_pos >= 0)
                {
                    var left = convert_sub (inner.substring (0, choose_pos));
                    var right = convert_sub (inner.substring (choose_pos + 7));
                    sb.append ("ncr((").append (left).append ("); (").append (right).append ("))");
                }
                else
                {
                    sb.append ("(").append (convert_sub (inner)).append (")");
                }
                continue;
            }

            if (c == '&' || c == '$')
            {
                next_char ();
                sb.append_c (' ');
                continue;
            }

            next_char ();
            sb.append_unichar (c);
        }
        return sb.str;
    }
}

private class IntegralEquation : Equation
{
    private string var_name;
    private double current_x;

    public IntegralEquation (string expression, string var_name)
    {
        base (expression);
        this.var_name = var_name;
        this.current_x = 0.0;
    }

    public bool eval_at (double x, out double y)
    {
        current_x = x;
        ErrorCode err;
        uint rep_base;
        var res = parse (out rep_base, out err);
        if (res == null || err != ErrorCode.NONE)
        {
            y = 0.0;
            return false;
        }
        y = res.to_double ();
        return y.is_finite () && !y.is_nan ();
    }

    public override bool variable_is_defined (string name)
    {
        return name == var_name;
    }

    public override Number? get_variable (string name)
    {
        if (name == var_name)
            return new Number.double (current_x);
        return null;
    }
}
