// Copyright (c) 2026 Fungusfriend
// SPDX-License-Identifier: MIT
// Version: 1.0.0

// PzJavap.cs - a self-contained Java class file disassembler (javap -c -p style output).
//
// Loaded by Dump-PzBytecode.ps1 through Add-Type, so it must stay C# 5 compatible
// (Windows PowerShell 5.1 compiles it with the .NET Framework compiler): no string
// interpolation, no ?. operator, no expression-bodied members, no out var.

using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;

// The same version as the Version: line above, so a script can read it at runtime. Bump both together.
[assembly: AssemblyInformationalVersion("1.0.0")]

namespace PzTools
{
    internal sealed class BeReader
    {
        private readonly byte[] b;
        public int Pos;

        public BeReader(byte[] data) { b = data; Pos = 0; }
        public BeReader(byte[] data, int pos) { b = data; Pos = pos; }

        public int Length { get { return b.Length; } }
        public int U1() { return b[Pos++]; }
        public int S1() { return (sbyte)b[Pos++]; }
        public int U2() { int v = (b[Pos] << 8) | b[Pos + 1]; Pos += 2; return v; }
        public int S2() { return (short)U2(); }
        public int S4()
        {
            int v = (b[Pos] << 24) | (b[Pos + 1] << 16) | (b[Pos + 2] << 8) | b[Pos + 3];
            Pos += 4;
            return v;
        }
        public long S8() { long hi = (uint)S4(); long lo = (uint)S4(); return (hi << 32) | lo; }
        public byte[] Bytes(int n)
        {
            byte[] r = new byte[n];
            Buffer.BlockCopy(b, Pos, r, 0, n);
            Pos += n;
            return r;
        }
    }

    internal sealed class Attr
    {
        public string Name;
        public byte[] Data;
    }

    internal sealed class Member
    {
        public int Access;
        public string Name;
        public string Desc;
        public List<Attr> Attrs;
    }

    internal sealed class LocalVar
    {
        public int Start, Length, Index;
        public string Name;
    }

    /// <summary>Parsed class file plus the text renderer.</summary>
    public sealed class JavaClass
    {
        // Constant pool
        private byte[] tags;
        private int[] cpA, cpB;
        private object[] cpVal;

        public int Minor, Major, Access;
        public string Name, SuperName;
        private List<string> interfaces = new List<string>();
        private List<Member> fields = new List<Member>();
        private List<Member> methods = new List<Member>();
        private List<Attr> attrs;
        private List<int[]> bootstrap; // [methodHandleIndex, arg0, arg1, ...]

        private StringBuilder sb;

        public static JavaClass Parse(byte[] data)
        {
            JavaClass c = new JavaClass();
            c.Read(new BeReader(data));
            return c;
        }

        private void Read(BeReader r)
        {
            if (r.S4() != unchecked((int)0xCAFEBABE)) throw new InvalidDataException("not a class file (bad magic)");
            Minor = r.U2();
            Major = r.U2();
            int n = r.U2();
            tags = new byte[n];
            cpA = new int[n];
            cpB = new int[n];
            cpVal = new object[n];
            for (int i = 1; i < n; i++)
            {
                int tag = r.U1();
                tags[i] = (byte)tag;
                switch (tag)
                {
                    case 1: cpVal[i] = ModifiedUtf8(r.Bytes(r.U2())); break;
                    case 3: cpVal[i] = r.S4(); break;
                    case 4: cpVal[i] = BitConverter.ToSingle(BitConverter.GetBytes(r.S4()), 0); break;
                    case 5: cpVal[i] = r.S8(); i++; break;
                    case 6: cpVal[i] = BitConverter.Int64BitsToDouble(r.S8()); i++; break;
                    case 7: case 8: case 16: case 19: case 20: cpA[i] = r.U2(); break;
                    case 9: case 10: case 11: case 12: case 17: case 18: cpA[i] = r.U2(); cpB[i] = r.U2(); break;
                    case 15: cpA[i] = r.U1(); cpB[i] = r.U2(); break;
                    default: throw new InvalidDataException("unknown constant pool tag " + tag + " at #" + i);
                }
            }
            Access = r.U2();
            Name = ClassRef(r.U2());
            int sup = r.U2();
            SuperName = sup == 0 ? null : ClassRef(sup);
            int ni = r.U2();
            for (int i = 0; i < ni; i++) interfaces.Add(ClassRef(r.U2()));
            int nf = r.U2();
            for (int i = 0; i < nf; i++) fields.Add(ReadMember(r));
            int nm = r.U2();
            for (int i = 0; i < nm; i++) methods.Add(ReadMember(r));
            attrs = ReadAttrs(r);

            Attr bsm = Find(attrs, "BootstrapMethods");
            if (bsm != null)
            {
                bootstrap = new List<int[]>();
                BeReader br = new BeReader(bsm.Data);
                int count = br.U2();
                for (int i = 0; i < count; i++)
                {
                    int mh = br.U2();
                    int na = br.U2();
                    int[] e = new int[na + 1];
                    e[0] = mh;
                    for (int j = 0; j < na; j++) e[j + 1] = br.U2();
                    bootstrap.Add(e);
                }
            }
        }

        private Member ReadMember(BeReader r)
        {
            Member m = new Member();
            m.Access = r.U2();
            m.Name = Utf8(r.U2());
            m.Desc = Utf8(r.U2());
            m.Attrs = ReadAttrs(r);
            return m;
        }

        private List<Attr> ReadAttrs(BeReader r)
        {
            int n = r.U2();
            List<Attr> list = new List<Attr>(n);
            for (int i = 0; i < n; i++)
            {
                Attr a = new Attr();
                a.Name = Utf8(r.U2());
                a.Data = r.Bytes(r.S4());
                list.Add(a);
            }
            return list;
        }

        private static Attr Find(List<Attr> list, string name)
        {
            foreach (Attr a in list) if (a.Name == name) return a;
            return null;
        }

        // Java class files use "modified UTF-8": every UTF-16 code unit is encoded on its own
        // (surrogates separately), and U+0000 is written as C0 80.
        private static string ModifiedUtf8(byte[] b)
        {
            StringBuilder s = new StringBuilder(b.Length);
            int i = 0;
            while (i < b.Length)
            {
                int x = b[i];
                if (x < 0x80) { s.Append((char)x); i++; }
                else if ((x & 0xE0) == 0xC0 && i + 1 < b.Length)
                {
                    s.Append((char)(((x & 0x1F) << 6) | (b[i + 1] & 0x3F)));
                    i += 2;
                }
                else if ((x & 0xF0) == 0xE0 && i + 2 < b.Length)
                {
                    s.Append((char)(((x & 0x0F) << 12) | ((b[i + 1] & 0x3F) << 6) | (b[i + 2] & 0x3F)));
                    i += 3;
                }
                else { s.Append('�'); i++; }
            }
            return s.ToString();
        }

        // ------------------------------------------------------------------ constant pool helpers

        private string Utf8(int i) { return (string)cpVal[i]; }
        private string ClassRef(int i) { return Utf8(cpA[i]); }

        private void NameAndType(int i, out string name, out string desc)
        {
            name = Utf8(cpA[i]);
            desc = Utf8(cpB[i]);
        }

        /// <summary>Field/Method/InterfaceMethod ref as "Owner.name(params) : ret" or "Owner.name : type".</summary>
        private string MemberRef(int i)
        {
            string owner = ClassRef(cpA[i]);
            string name, desc;
            NameAndType(cpB[i], out name, out desc);
            return MemberText(owner, name, desc);
        }

        private static string MemberText(string owner, string name, string desc)
        {
            string ownerText = owner.StartsWith("[") ? TypeFromDesc(owner) : ClassName(owner);
            if (desc.StartsWith("("))
            {
                List<string> ps; string ret;
                ParseMethodDesc(desc, out ps, out ret);
                return ownerText + "." + name + "(" + string.Join(", ", ps.ToArray()) + ") : " + ret;
            }
            return ownerText + "." + name + " : " + TypeFromDesc(desc);
        }

        private static readonly string[] HandleKinds =
        {
            "?", "getField", "getStatic", "putField", "putStatic",
            "invokeVirtual", "invokeStatic", "invokeSpecial", "newInvokeSpecial", "invokeInterface"
        };

        private string MethodHandle(int i)
        {
            int kind = cpA[i];
            string k = kind < HandleKinds.Length ? HandleKinds[kind] : ("kind" + kind);
            return k + " " + MemberRef(cpB[i]);
        }

        /// <summary>Renders a loadable constant (ldc operand, bootstrap argument).</summary>
        private string Constant(int i)
        {
            switch (tags[i])
            {
                case 3: return ((int)cpVal[i]).ToString(CultureInfo.InvariantCulture);
                case 4: return FloatText((float)cpVal[i]);
                case 5: return ((long)cpVal[i]).ToString(CultureInfo.InvariantCulture) + "L";
                case 6: return DoubleText((double)cpVal[i]);
                case 7:
                    {
                        string n = ClassRef(i);
                        return (n.StartsWith("[") ? TypeFromDesc(n) : ClassName(n)) + ".class";
                    }
                case 8: return Quote(Utf8(cpA[i]));
                case 15: return "MethodHandle " + MethodHandle(i);
                case 16: return "MethodType " + MethodTypeText(Utf8(cpA[i]));
                case 17:
                    {
                        string name, desc;
                        NameAndType(cpB[i], out name, out desc);
                        return "dynamic #" + cpA[i] + " " + name + " : " + TypeFromDesc(desc);
                    }
                default: return "#" + i;
            }
        }

        private static string MethodTypeText(string desc)
        {
            List<string> ps; string ret;
            ParseMethodDesc(desc, out ps, out ret);
            return "(" + string.Join(", ", ps.ToArray()) + ") : " + ret;
        }

        // ------------------------------------------------------------------ type names

        /// <summary>java/lang/String -> String, zombie/iso/IsoCell -> zombie.iso.IsoCell</summary>
        public static string ClassName(string internalName)
        {
            string n = internalName.Replace('/', '.');
            if (n.StartsWith("java.lang.") && n.IndexOf('.', 10) < 0) n = n.Substring(10);
            return n;
        }

        private static string SimpleName(string internalName)
        {
            int slash = internalName.LastIndexOf('/');
            string s = internalName.Substring(slash + 1);
            int dollar = s.LastIndexOf('$');
            return dollar >= 0 && dollar < s.Length - 1 ? s.Substring(dollar + 1) : s;
        }

        public static string TypeFromDesc(string d)
        {
            int i = 0;
            return TypeFromDesc(d, ref i);
        }

        private static string TypeFromDesc(string d, ref int i)
        {
            int dims = 0;
            while (d[i] == '[') { dims++; i++; }
            string t;
            switch (d[i])
            {
                case 'B': t = "byte"; break;
                case 'C': t = "char"; break;
                case 'D': t = "double"; break;
                case 'F': t = "float"; break;
                case 'I': t = "int"; break;
                case 'J': t = "long"; break;
                case 'S': t = "short"; break;
                case 'Z': t = "boolean"; break;
                case 'V': t = "void"; break;
                case 'L':
                    {
                        int semi = d.IndexOf(';', i);
                        t = ClassName(d.Substring(i + 1, semi - i - 1));
                        i = semi;
                        break;
                    }
                default: throw new FormatException("bad descriptor: " + d);
            }
            i++;
            for (int k = 0; k < dims; k++) t += "[]";
            return t;
        }

        private static void ParseMethodDesc(string d, out List<string> ps, out string ret)
        {
            ps = new List<string>();
            int i = 1;
            while (d[i] != ')') ps.Add(TypeFromDesc(d, ref i));
            i++;
            ret = TypeFromDesc(d, ref i);
        }

        // Generic signatures (the Signature attribute), rendered as Java source.
        private static string SigType(string s, ref int i)
        {
            char c = s[i];
            switch (c)
            {
                case '[': i++; return SigType(s, ref i) + "[]";
                case 'T':
                    {
                        int semi = s.IndexOf(';', i);
                        string t = s.Substring(i + 1, semi - i - 1);
                        i = semi + 1;
                        return t;
                    }
                case 'L':
                    {
                        i++;
                        StringBuilder outp = new StringBuilder();
                        int start = i;
                        while (s[i] != '<' && s[i] != '.' && s[i] != ';') i++;
                        outp.Append(ClassName(s.Substring(start, i - start)));
                        if (s[i] == '<') outp.Append(SigTypeArgs(s, ref i));
                        while (s[i] == '.')
                        {
                            i++;
                            start = i;
                            while (s[i] != '<' && s[i] != '.' && s[i] != ';') i++;
                            outp.Append('.').Append(s.Substring(start, i - start));
                            if (s[i] == '<') outp.Append(SigTypeArgs(s, ref i));
                        }
                        i++; // ';'
                        return outp.ToString();
                    }
                default:
                    return TypeFromDesc(s, ref i);
            }
        }

        private static string SigTypeArgs(string s, ref int i)
        {
            i++; // '<'
            List<string> args = new List<string>();
            while (s[i] != '>')
            {
                char c = s[i];
                if (c == '*') { args.Add("?"); i++; }
                else if (c == '+') { i++; args.Add("? extends " + SigType(s, ref i)); }
                else if (c == '-') { i++; args.Add("? super " + SigType(s, ref i)); }
                else args.Add(SigType(s, ref i));
            }
            i++; // '>'
            return "<" + string.Join(", ", args.ToArray()) + ">";
        }

        private static string SigTypeParams(string s, ref int i)
        {
            if (s[i] != '<') return "";
            i++;
            List<string> ps = new List<string>();
            while (s[i] != '>')
            {
                int colon = s.IndexOf(':', i);
                string name = s.Substring(i, colon - i);
                i = colon;
                List<string> bounds = new List<string>();
                while (s[i] == ':')
                {
                    i++;
                    if (s[i] == ':' || s[i] == '>') continue; // empty class bound
                    string b = SigType(s, ref i);
                    if (b != "Object") bounds.Add(b);
                }
                ps.Add(bounds.Count == 0 ? name : name + " extends " + string.Join(" & ", bounds.ToArray()));
            }
            i++;
            return "<" + string.Join(", ", ps.ToArray()) + ">";
        }

        // ------------------------------------------------------------------ text helpers

        // Shortest text that parses back to the same value, like Java's Float/Double.toString.
        private static string Shortest(float f)
        {
            for (int p = 1; p < 9; p++)
            {
                string s = f.ToString("G" + p, CultureInfo.InvariantCulture);
                float back;
                if (float.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out back) && back == f) return s;
            }
            return f.ToString("G9", CultureInfo.InvariantCulture);
        }

        private static string Shortest(double d)
        {
            for (int p = 1; p < 17; p++)
            {
                string s = d.ToString("G" + p, CultureInfo.InvariantCulture);
                double back;
                if (double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out back) && back == d) return s;
            }
            return d.ToString("G17", CultureInfo.InvariantCulture);
        }

        // Re-lays out .NET digits (5, 1E+08, 0.001) the way Java does: plain notation with at least
        // one fraction digit for 1e-3 <= |x| < 1e7, otherwise d.dddEn.
        private static string JavaNumber(string s)
        {
            bool neg = s.StartsWith("-");
            if (neg) s = s.Substring(1);
            int exp = 0;
            int e = s.IndexOf('E');
            if (e >= 0)
            {
                exp = int.Parse(s.Substring(e + 1), NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture);
                s = s.Substring(0, e);
            }
            int dot = s.IndexOf('.');
            string intPart = dot < 0 ? s : s.Substring(0, dot);
            string all = intPart + (dot < 0 ? "" : s.Substring(dot + 1));
            string digits = all.TrimStart('0');
            int pointPos = intPart.Length + exp - (all.Length - digits.Length); // digits before the point
            digits = digits.TrimEnd('0');
            string sign = neg ? "-" : "";
            if (digits.Length == 0) return sign + "0.0";

            int sciExp = pointPos - 1;
            if (sciExp >= -3 && sciExp < 7)
            {
                if (pointPos <= 0) return sign + "0." + new string('0', -pointPos) + digits;
                if (pointPos >= digits.Length) return sign + digits + new string('0', pointPos - digits.Length) + ".0";
                return sign + digits.Substring(0, pointPos) + "." + digits.Substring(pointPos);
            }
            return sign + digits.Substring(0, 1) + "." + (digits.Length > 1 ? digits.Substring(1) : "0") +
                   "E" + sciExp.ToString(CultureInfo.InvariantCulture);
        }

        private static string FloatText(float f)
        {
            if (float.IsNaN(f)) return "NaNf";
            if (float.IsPositiveInfinity(f)) return "Infinityf";
            if (float.IsNegativeInfinity(f)) return "-Infinityf";
            string s = JavaNumber(Shortest(f));
            return s + "f";
        }

        private static string DoubleText(double d)
        {
            if (double.IsNaN(d)) return "NaN";
            if (double.IsPositiveInfinity(d)) return "Infinity";
            if (double.IsNegativeInfinity(d)) return "-Infinity";
            string s = JavaNumber(Shortest(d));
            return s + "d";
        }

        private static string Quote(string s)
        {
            StringBuilder q = new StringBuilder(s.Length + 2);
            q.Append('"');
            foreach (char c in s)
            {
                switch (c)
                {
                    case '"': q.Append("\\\""); break;
                    case '\\': q.Append("\\\\"); break;
                    case '\n': q.Append("\\n"); break;
                    case '\r': q.Append("\\r"); break;
                    case '\t': q.Append("\\t"); break;
                    default:
                        if (c < 0x20 || c == 0x7F) q.Append("\\u").Append(((int)c).ToString("x4"));
                        else q.Append(c);
                        break;
                }
            }
            q.Append('"');
            return q.ToString();
        }

        private static string Modifiers(int acc, bool isMethod, bool isField)
        {
            List<string> m = new List<string>();
            if ((acc & 0x0001) != 0) m.Add("public");
            if ((acc & 0x0002) != 0) m.Add("private");
            if ((acc & 0x0004) != 0) m.Add("protected");
            if ((acc & 0x0008) != 0) m.Add("static");
            if ((acc & 0x0010) != 0) m.Add("final");
            if (isMethod)
            {
                if ((acc & 0x0020) != 0) m.Add("synchronized");
                if ((acc & 0x0100) != 0) m.Add("native");
                if ((acc & 0x0400) != 0) m.Add("abstract");
                if ((acc & 0x0800) != 0) m.Add("strictfp");
            }
            if (isField)
            {
                if ((acc & 0x0040) != 0) m.Add("volatile");
                if ((acc & 0x0080) != 0) m.Add("transient");
            }
            return m.Count == 0 ? "" : string.Join(" ", m.ToArray()) + " ";
        }

        private static string FlagComments(int acc, bool isMethod)
        {
            List<string> f = new List<string>();
            if ((acc & 0x1000) != 0) f.Add("synthetic");
            if (isMethod && (acc & 0x0040) != 0) f.Add("bridge");
            if (isMethod && (acc & 0x0080) != 0) f.Add("varargs");
            if (!isMethod && (acc & 0x4000) != 0) f.Add("enum constant");
            return f.Count == 0 ? "" : "  // " + string.Join(", ", f.ToArray());
        }

        // ------------------------------------------------------------------ annotations

        private string Annotation(BeReader r)
        {
            string type = TypeFromDesc(Utf8(r.U2()));
            int n = r.U2();
            List<string> pairs = new List<string>();
            for (int i = 0; i < n; i++)
            {
                string name = Utf8(r.U2());
                string v = ElementValue(r);
                pairs.Add(n == 1 && name == "value" ? v : name + " = " + v);
            }
            return "@" + type + (n == 0 ? "" : "(" + string.Join(", ", pairs.ToArray()) + ")");
        }

        private string ElementValue(BeReader r)
        {
            char tag = (char)r.U1();
            switch (tag)
            {
                case 'B': case 'I': case 'S': case 'D': case 'F': case 'J': return Constant(r.U2());
                case 'Z': return ((int)cpVal[r.U2()]) != 0 ? "true" : "false";
                case 'C': return "'" + (char)(int)cpVal[r.U2()] + "'";
                case 's': return Quote(Utf8(r.U2()));
                case 'e':
                    {
                        string t = TypeFromDesc(Utf8(r.U2()));
                        return t + "." + Utf8(r.U2());
                    }
                case 'c': return TypeFromDesc(Utf8(r.U2())) + ".class";
                case '@': return Annotation(r);
                case '[':
                    {
                        int n = r.U2();
                        List<string> vs = new List<string>();
                        for (int i = 0; i < n; i++) vs.Add(ElementValue(r));
                        return "{" + string.Join(", ", vs.ToArray()) + "}";
                    }
                default: throw new InvalidDataException("bad annotation element tag " + tag);
            }
        }

        private void WriteAnnotations(List<Attr> list, string indent)
        {
            foreach (Attr a in list)
            {
                if (a.Name != "RuntimeVisibleAnnotations" && a.Name != "RuntimeInvisibleAnnotations") continue;
                BeReader r = new BeReader(a.Data);
                int n = r.U2();
                for (int i = 0; i < n; i++) sb.Append(indent).Append(Annotation(r)).Append('\n');
            }
        }

        // ------------------------------------------------------------------ rendering

        public string Render(bool signaturesOnly)
        {
            sb = new StringBuilder(4096);

            Attr src = Find(attrs, "SourceFile");
            sb.Append("// class ").Append(ClassName(Name));
            if (src != null) sb.Append("  (source: ").Append(Utf8(new BeReader(src.Data).U2())).Append(')');
            sb.Append("  class-file ").Append(Major).Append('.').Append(Minor);
            if (Major >= 45) sb.Append(" = Java ").Append(Major <= 48 ? "1." + (Major - 44) : (Major - 44).ToString());
            sb.Append('\n');

            WriteAnnotations(attrs, "");
            sb.Append(HeaderLine()).Append(" {\n");

            foreach (Member f in fields) WriteField(f);
            if (fields.Count > 0 && methods.Count > 0) sb.Append('\n');
            bool first = true;
            foreach (Member m in methods)
            {
                if (!first && !signaturesOnly) sb.Append('\n');
                first = false;
                WriteMethod(m, signaturesOnly);
            }
            sb.Append("}\n");
            return sb.ToString();
        }

        /// <summary>One-line declaration, e.g. "public class zombie.Foo extends Bar implements Baz".</summary>
        public string HeaderLine()
        {
            bool isInterface = (Access & 0x0200) != 0;
            bool isAnnotation = (Access & 0x2000) != 0;
            bool isEnum = (Access & 0x4000) != 0;
            bool isRecord = Find(attrs, "Record") != null;
            bool isModule = (Access & 0x8000) != 0;

            int acc = Access & ~0x0020; // ACC_SUPER is noise
            if (isInterface) acc &= ~0x0400;
            if (isEnum || isRecord) acc &= ~0x0010;
            StringBuilder h = new StringBuilder();
            h.Append(Modifiers(acc & 0x0411, false, false)); // public, final, abstract
            if ((Access & 0x1000) != 0) h.Append("/*synthetic*/ ");
            h.Append(isModule ? "module " : isAnnotation ? "@interface " : isInterface ? "interface " :
                     isEnum ? "enum " : isRecord ? "record " : "class ");
            h.Append(ClassName(Name));

            string superText = null;
            List<string> ifaces = new List<string>();
            foreach (string s in interfaces) ifaces.Add(ClassName(s));

            Attr sig = Find(attrs, "Signature");
            if (sig != null)
            {
                try
                {
                    string s = Utf8(new BeReader(sig.Data).U2());
                    int i = 0;
                    h.Append(SigTypeParams(s, ref i));
                    superText = SigType(s, ref i);
                    ifaces.Clear();
                    while (i < s.Length) ifaces.Add(SigType(s, ref i));
                }
                catch (Exception)
                {
                    superText = null;
                }
            }
            if (superText == null && SuperName != null) superText = ClassName(SuperName);

            bool hideSuper = superText == null || superText == "Object" ||
                             (isEnum && superText.StartsWith("Enum")) ||
                             (isRecord && superText == "Record");
            if (isAnnotation) ifaces.Remove("java.lang.annotation.Annotation");
            if (!hideSuper && !isInterface) h.Append(" extends ").Append(superText);
            if (ifaces.Count > 0)
                h.Append(isInterface ? " extends " : " implements ").Append(string.Join(", ", ifaces.ToArray()));

            Attr permits = Find(attrs, "PermittedSubclasses");
            if (permits != null)
            {
                BeReader r = new BeReader(permits.Data);
                int n = r.U2();
                List<string> ps = new List<string>();
                for (int i = 0; i < n; i++) ps.Add(ClassName(ClassRef(r.U2())));
                h.Append(" permits ").Append(string.Join(", ", ps.ToArray()));
            }
            return h.ToString();
        }

        private void WriteField(Member f)
        {
            WriteAnnotations(f.Attrs, "  ");
            string type = TypeFromDesc(f.Desc);
            Attr sig = Find(f.Attrs, "Signature");
            if (sig != null)
            {
                try { int i = 0; type = SigType(Utf8(new BeReader(sig.Data).U2()), ref i); }
                catch (Exception) { }
            }
            sb.Append("  ").Append(Modifiers(f.Access, false, true)).Append(type).Append(' ').Append(f.Name);
            Attr cv = Find(f.Attrs, "ConstantValue");
            if (cv != null)
            {
                int idx = new BeReader(cv.Data).U2();
                string v = Constant(idx);
                if (f.Desc == "Z" && tags[idx] == 3) v = ((int)cpVal[idx]) != 0 ? "true" : "false";
                else if (f.Desc == "C" && tags[idx] == 3) v = "'" + Quote(((char)(int)cpVal[idx]).ToString()).Trim('"') + "'";
                sb.Append(" = ").Append(v);
            }
            sb.Append(';').Append(FlagComments(f.Access, false)).Append('\n');
        }

        private List<LocalVar> ReadLocals(Attr code, out int maxStack, out int maxLocals, out byte[] bytecode,
                                          out BeReader afterCode, out SortedDictionary<int, int> lines)
        {
            BeReader r = new BeReader(code.Data);
            maxStack = r.U2();
            maxLocals = r.U2();
            bytecode = r.Bytes(r.S4());
            afterCode = new BeReader(code.Data, r.Pos);
            int nex = r.U2();
            r.Pos += nex * 8;
            List<Attr> codeAttrs = ReadAttrs(r);

            List<LocalVar> locals = new List<LocalVar>();
            lines = new SortedDictionary<int, int>();
            foreach (Attr a in codeAttrs)
            {
                if (a.Name == "LocalVariableTable")
                {
                    BeReader lr = new BeReader(a.Data);
                    int n = lr.U2();
                    for (int i = 0; i < n; i++)
                    {
                        LocalVar lv = new LocalVar();
                        lv.Start = lr.U2();
                        lv.Length = lr.U2();
                        lv.Name = Utf8(lr.U2());
                        lr.U2(); // descriptor
                        lv.Index = lr.U2();
                        locals.Add(lv);
                    }
                }
                else if (a.Name == "LineNumberTable")
                {
                    BeReader lr = new BeReader(a.Data);
                    int n = lr.U2();
                    for (int i = 0; i < n; i++)
                    {
                        int pc = lr.U2();
                        int line = lr.U2();
                        if (!lines.ContainsKey(pc)) lines[pc] = line;
                    }
                }
            }
            return locals;
        }

        private void WriteMethod(Member m, bool signaturesOnly)
        {
            bool isStatic = (m.Access & 0x0008) != 0;
            List<string> ptypes; string ret;
            ParseMethodDesc(m.Desc, out ptypes, out ret);
            string typeParams = "";

            Attr sig = Find(m.Attrs, "Signature");
            if (sig != null)
            {
                try
                {
                    string s = Utf8(new BeReader(sig.Data).U2());
                    int i = 0;
                    string tp = SigTypeParams(s, ref i);
                    List<string> gp = new List<string>();
                    i++; // '('
                    while (s[i] != ')') gp.Add(SigType(s, ref i));
                    i++;
                    string gret = SigType(s, ref i);
                    // Signatures of inner-class constructors can omit synthetic parameters.
                    if (gp.Count == ptypes.Count) { ptypes = gp; ret = gret; typeParams = tp; }
                }
                catch (Exception) { }
            }

            Attr code = Find(m.Attrs, "Code");
            int maxStack = 0, maxLocals = 0;
            byte[] bytecode = null;
            BeReader afterCode = null;
            SortedDictionary<int, int> lines = null;
            List<LocalVar> locals = null;
            if (code != null) locals = ReadLocals(code, out maxStack, out maxLocals, out bytecode, out afterCode, out lines);

            // Parameter names: MethodParameters attribute, else the local variable table.
            List<string> pnames = new List<string>();
            Attr mp = Find(m.Attrs, "MethodParameters");
            if (mp != null)
            {
                BeReader r = new BeReader(mp.Data);
                int n = r.U1();
                for (int i = 0; i < n; i++)
                {
                    int ni = r.U2();
                    r.U2();
                    pnames.Add(ni == 0 ? null : Utf8(ni));
                }
            }
            if (pnames.Count != ptypes.Count && locals != null)
            {
                pnames.Clear();
                List<string> rawTypes; string unused;
                ParseMethodDesc(m.Desc, out rawTypes, out unused);
                int slot = isStatic ? 0 : 1;
                foreach (string t in rawTypes)
                {
                    string found = null;
                    foreach (LocalVar lv in locals) if (lv.Index == slot && lv.Start == 0) { found = lv.Name; break; }
                    pnames.Add(found);
                    slot += (t == "long" || t == "double") ? 2 : 1;
                }
            }

            List<string> plist = new List<string>();
            bool varargs = (m.Access & 0x0080) != 0;
            for (int i = 0; i < ptypes.Count; i++)
            {
                string t = ptypes[i];
                if (varargs && i == ptypes.Count - 1 && t.EndsWith("[]")) t = t.Substring(0, t.Length - 2) + "...";
                string pn = i < pnames.Count ? pnames[i] : null;
                plist.Add(pn == null ? t : t + " " + pn);
            }

            WriteAnnotations(m.Attrs, "  ");
            sb.Append("  ");
            if (m.Name == "<clinit>")
            {
                sb.Append("static {}");
            }
            else
            {
                sb.Append(Modifiers(m.Access, true, false));
                if (typeParams.Length > 0) sb.Append(typeParams).Append(' ');
                if (m.Name == "<init>") sb.Append(SimpleName(Name));
                else sb.Append(ret).Append(' ').Append(m.Name);
                sb.Append('(').Append(string.Join(", ", plist.ToArray())).Append(')');

                Attr ex = Find(m.Attrs, "Exceptions");
                if (ex != null)
                {
                    BeReader r = new BeReader(ex.Data);
                    int n = r.U2();
                    List<string> th = new List<string>();
                    for (int i = 0; i < n; i++) th.Add(ClassName(ClassRef(r.U2())));
                    if (n > 0) sb.Append(" throws ").Append(string.Join(", ", th.ToArray()));
                }
            }
            sb.Append(';').Append(FlagComments(m.Access, true)).Append('\n');
            if (m.Name != "<clinit>") sb.Append("    descriptor: ").Append(m.Desc).Append('\n');

            if (signaturesOnly || code == null) return;

            sb.Append("    Code: stack=").Append(maxStack).Append(", locals=").Append(maxLocals)
              .Append(", bytes=").Append(bytecode.Length).Append('\n');
            WriteCode(bytecode, locals, lines);

            int nex = afterCode.U2();
            if (nex > 0)
            {
                sb.Append("    Exception table:\n");
                for (int i = 0; i < nex; i++)
                {
                    int start = afterCode.U2(), end = afterCode.U2(), handler = afterCode.U2(), type = afterCode.U2();
                    sb.Append("      try [").Append(start).Append(", ").Append(end).Append(") -> ").Append(handler)
                      .Append("  catch ").Append(type == 0 ? "any" : ClassName(ClassRef(type))).Append('\n');
                }
            }
        }

        // ------------------------------------------------------------------ bytecode

        private const byte F_NONE = 0, F_S1 = 1, F_S2 = 2, F_CP1 = 3, F_CP2 = 4, F_LOCAL = 5, F_IINC = 6,
                           F_BR2 = 7, F_BR4 = 8, F_TABLE = 9, F_LOOKUP = 10, F_IFACE = 11, F_INDY = 12,
                           F_WIDE = 13, F_MULTI = 14, F_ATYPE = 15;

        private static readonly string[] OpNames;
        private static readonly byte[] OpFormat = new byte[256];

        static JavaClass()
        {
            const string names =
                "nop aconst_null iconst_m1 iconst_0 iconst_1 iconst_2 iconst_3 iconst_4 iconst_5 lconst_0 lconst_1 " +
                "fconst_0 fconst_1 fconst_2 dconst_0 dconst_1 bipush sipush ldc ldc_w ldc2_w iload lload fload dload " +
                "aload iload_0 iload_1 iload_2 iload_3 lload_0 lload_1 lload_2 lload_3 fload_0 fload_1 fload_2 fload_3 " +
                "dload_0 dload_1 dload_2 dload_3 aload_0 aload_1 aload_2 aload_3 iaload laload faload daload aaload " +
                "baload caload saload istore lstore fstore dstore astore istore_0 istore_1 istore_2 istore_3 lstore_0 " +
                "lstore_1 lstore_2 lstore_3 fstore_0 fstore_1 fstore_2 fstore_3 dstore_0 dstore_1 dstore_2 dstore_3 " +
                "astore_0 astore_1 astore_2 astore_3 iastore lastore fastore dastore aastore bastore castore sastore " +
                "pop pop2 dup dup_x1 dup_x2 dup2 dup2_x1 dup2_x2 swap iadd ladd fadd dadd isub lsub fsub dsub imul " +
                "lmul fmul dmul idiv ldiv fdiv ddiv irem lrem frem drem ineg lneg fneg dneg ishl lshl ishr lshr iushr " +
                "lushr iand land ior lor ixor lxor iinc i2l i2f i2d l2i l2f l2d f2i f2l f2d d2i d2l d2f i2b i2c i2s " +
                "lcmp fcmpl fcmpg dcmpl dcmpg ifeq ifne iflt ifge ifgt ifle if_icmpeq if_icmpne if_icmplt if_icmpge " +
                "if_icmpgt if_icmple if_acmpeq if_acmpne goto jsr ret tableswitch lookupswitch ireturn lreturn " +
                "freturn dreturn areturn return getstatic putstatic getfield putfield invokevirtual invokespecial " +
                "invokestatic invokeinterface invokedynamic new newarray anewarray arraylength athrow checkcast " +
                "instanceof monitorenter monitorexit wide multianewarray ifnull ifnonnull goto_w jsr_w";
            OpNames = names.Split(' ');
            if (OpNames.Length != 202) throw new InvalidOperationException("opcode table has " + OpNames.Length + " entries");

            OpFormat[16] = F_S1;
            OpFormat[17] = F_S2;
            OpFormat[18] = F_CP1;
            foreach (int op in new[] { 19, 20, 178, 179, 180, 181, 182, 183, 184, 187, 189, 192, 193 }) OpFormat[op] = F_CP2;
            foreach (int op in new[] { 21, 22, 23, 24, 25, 54, 55, 56, 57, 58, 169 }) OpFormat[op] = F_LOCAL;
            OpFormat[132] = F_IINC;
            for (int op = 153; op <= 168; op++) OpFormat[op] = F_BR2;
            OpFormat[198] = F_BR2;
            OpFormat[199] = F_BR2;
            OpFormat[200] = F_BR4;
            OpFormat[201] = F_BR4;
            OpFormat[170] = F_TABLE;
            OpFormat[171] = F_LOOKUP;
            OpFormat[185] = F_IFACE;
            OpFormat[186] = F_INDY;
            OpFormat[196] = F_WIDE;
            OpFormat[197] = F_MULTI;
            OpFormat[188] = F_ATYPE;
        }

        private static readonly string[] ArrayTypes = { "", "", "", "", "boolean", "char", "float", "double", "byte", "short", "int", "long" };

        private static string LocalName(List<LocalVar> locals, int index, int pc, int nextPc, bool isStore)
        {
            if (locals == null) return null;
            // A store makes the variable live from the next instruction on.
            int at = isStore ? nextPc : pc;
            foreach (LocalVar lv in locals)
            {
                if (lv.Index == index && at >= lv.Start && at < lv.Start + lv.Length) return lv.Name;
            }
            if (isStore)
                foreach (LocalVar lv in locals)
                    if (lv.Index == index && at == lv.Start + lv.Length) return lv.Name; // dead store at scope end
            return null;
        }

        private void WriteCode(byte[] code, List<LocalVar> locals, SortedDictionary<int, int> lines)
        {
            BeReader r = new BeReader(code);
            while (r.Pos < code.Length)
            {
                int pc = r.Pos;
                int line;
                if (lines != null && lines.TryGetValue(pc, out line)) sb.Append("      // line ").Append(line).Append('\n');

                int op = r.U1();
                string name = op < OpNames.Length ? OpNames[op] : ("op_" + op);
                string operand = "";
                string comment = null;
                int localIndex = -1;

                switch (OpFormat[op])
                {
                    case F_S1: operand = r.S1().ToString(CultureInfo.InvariantCulture); break;
                    case F_S2: operand = r.S2().ToString(CultureInfo.InvariantCulture); break;
                    case F_CP1: operand = Constant(r.U1()); break;
                    case F_CP2: operand = CpOperand(op, r.U2()); break;
                    case F_LOCAL: localIndex = r.U1(); operand = localIndex.ToString(CultureInfo.InvariantCulture); break;
                    case F_IINC:
                        localIndex = r.U1();
                        operand = localIndex + ", " + r.S1();
                        break;
                    case F_BR2: operand = (pc + r.S2()).ToString(CultureInfo.InvariantCulture); break;
                    case F_BR4: operand = (pc + r.S4()).ToString(CultureInfo.InvariantCulture); break;
                    case F_IFACE: operand = MemberRef(r.U2()); r.Pos += 2; break;
                    case F_INDY: operand = InvokeDynamic(r.U2()); r.Pos += 2; break;
                    case F_MULTI:
                        {
                            int ci = r.U2();
                            int dims = r.U1();
                            operand = TypeFromDesc(ClassRef(ci)) + ", dims=" + dims;
                            break;
                        }
                    case F_ATYPE:
                        {
                            int t = r.U1();
                            operand = t < ArrayTypes.Length && ArrayTypes[t].Length > 0 ? ArrayTypes[t] : ("type" + t);
                            break;
                        }
                    case F_WIDE:
                        {
                            int wop = r.U1();
                            name = "wide " + (wop < OpNames.Length ? OpNames[wop] : ("op_" + wop));
                            localIndex = r.U2();
                            operand = localIndex.ToString(CultureInfo.InvariantCulture);
                            if (wop == 132) operand += ", " + r.S2();
                            break;
                        }
                    case F_TABLE:
                        {
                            r.Pos = (r.Pos + 3) & ~3;
                            int def = pc + r.S4(), lo = r.S4(), hi = r.S4();
                            Instr(pc, name, "{ // " + lo + " to " + hi, null);
                            for (long k = lo; k <= hi; k++)
                                sb.Append("                ").Append(k.ToString(CultureInfo.InvariantCulture).PadLeft(10))
                                  .Append(": ").Append(pc + r.S4()).Append('\n');
                            sb.Append("                   default: ").Append(def).Append(" }\n");
                            continue;
                        }
                    case F_LOOKUP:
                        {
                            r.Pos = (r.Pos + 3) & ~3;
                            int def = pc + r.S4(), n = r.S4();
                            Instr(pc, name, "{ // " + n + " cases", null);
                            for (int k = 0; k < n; k++)
                            {
                                int key = r.S4();
                                sb.Append("                ").Append(key.ToString(CultureInfo.InvariantCulture).PadLeft(10))
                                  .Append(": ").Append(pc + r.S4()).Append('\n');
                            }
                            sb.Append("                   default: ").Append(def).Append(" }\n");
                            continue;
                        }
                }

                if (localIndex < 0)
                {
                    if (op >= 26 && op <= 45) localIndex = (op - 26) % 4;
                    else if (op >= 59 && op <= 78) localIndex = (op - 59) % 4;
                }
                if (localIndex >= 0) {
                    bool isStore = (op >= 54 && op <= 78) || (op == 196 && code[pc + 1] >= 54 && code[pc + 1] <= 58);
                    comment = LocalName(locals, localIndex, pc, r.Pos, isStore);
                }

                Instr(pc, name, operand, comment);
            }
        }

        private void Instr(int pc, string name, string operand, string comment)
        {
            sb.Append(pc.ToString(CultureInfo.InvariantCulture).PadLeft(10)).Append(": ");
            if (operand.Length == 0) sb.Append(name);
            else sb.Append(name.PadRight(16)).Append(operand);
            if (comment != null) sb.Append("  // ").Append(comment);
            sb.Append('\n');
        }

        private string CpOperand(int op, int idx)
        {
            switch (op)
            {
                case 19: case 20: return Constant(idx);
                case 187: case 189: case 192: case 193:
                    {
                        string n = ClassRef(idx);
                        return n.StartsWith("[") ? TypeFromDesc(n) : ClassName(n);
                    }
                default: return MemberRef(idx);
            }
        }

        private string InvokeDynamic(int idx)
        {
            string name, desc;
            NameAndType(cpB[idx], out name, out desc);
            if (bootstrap == null || cpA[idx] >= bootstrap.Count) return name + MethodTypeText(desc);
            int[] bsm = bootstrap[cpA[idx]];
            int mh = bsm[0];
            string bsmOwner = ClassRef(cpA[cpB[mh]]);
            string bsmName, bsmDesc;
            NameAndType(cpB[cpB[mh]], out bsmName, out bsmDesc);

            List<string> ps; string ret;
            ParseMethodDesc(desc, out ps, out ret);

            // Lambdas and method references: show which method actually runs.
            if (bsmOwner == "java/lang/invoke/LambdaMetafactory" && bsm.Length >= 3 && tags[bsm[2]] == 15)
            {
                string impl = MemberRef(cpB[bsm[2]]);
                return ret + "::" + name + "  lambda -> " + impl;
            }
            // String concatenation: show the template with {} for each argument.
            if (bsmOwner == "java/lang/invoke/StringConcatFactory" && bsmName == "makeConcatWithConstants" &&
                bsm.Length >= 2 && tags[bsm[1]] == 8)
            {
                string recipe = Utf8(cpA[bsm[1]]);
                StringBuilder t = new StringBuilder();
                int ci = 2;
                foreach (char c in recipe)
                {
                    if (c == '\u0001') t.Append("{}");
                    else if (c == '\u0002' && ci < bsm.Length) t.Append("{").Append(Constant(bsm[ci++])).Append("}");
                    else t.Append(c);
                }
                return "concat " + Quote(t.ToString());
            }
            List<string> args = new List<string>();
            for (int i = 1; i < bsm.Length; i++) args.Add(Constant(bsm[i]));
            return name + MethodTypeText(desc) + "  bootstrap " + ClassName(bsmOwner) + "." + bsmName +
                   (args.Count > 0 ? " [" + string.Join(", ", args.ToArray()) + "]" : "");
        }
    }

    // ---------------------------------------------------------------------- class sources

    /// <summary>A jar/zip, a folder of loose .class files, or a single .class file.</summary>
    public sealed class ClassSource : IDisposable
    {
        private ZipArchive zip;
        private Dictionary<string, ZipArchiveEntry> entries;
        private string dir;
        private string singleFile;
        private List<string> names = new List<string>();

        public ClassSource(string path)
        {
            if (Directory.Exists(path))
            {
                dir = Path.GetFullPath(path).TrimEnd('\\', '/');
                foreach (string f in Directory.EnumerateFiles(dir, "*.class", SearchOption.AllDirectories))
                {
                    string rel = f.Substring(dir.Length + 1).Replace('\\', '/');
                    names.Add(rel.Substring(0, rel.Length - 6));
                }
            }
            else if (path.EndsWith(".class", StringComparison.OrdinalIgnoreCase))
            {
                singleFile = path;
                names.Add(Path.GetFileNameWithoutExtension(path));
            }
            else
            {
                zip = new ZipArchive(File.OpenRead(path), ZipArchiveMode.Read);
                entries = new Dictionary<string, ZipArchiveEntry>(StringComparer.Ordinal);
                foreach (ZipArchiveEntry e in zip.Entries)
                {
                    string n = e.FullName;
                    if (!n.EndsWith(".class", StringComparison.Ordinal) || n.StartsWith("META-INF/", StringComparison.Ordinal)) continue;
                    n = n.Substring(0, n.Length - 6);
                    entries[n] = e;
                    names.Add(n);
                }
            }
            names.Sort(StringComparer.Ordinal);
        }

        /// <summary>Internal class names, e.g. zombie/characters/IsoPlayer, sorted.</summary>
        public List<string> Names { get { return names; } }

        public byte[] Read(string name)
        {
            if (singleFile != null) return File.ReadAllBytes(singleFile);
            if (dir != null) return File.ReadAllBytes(Path.Combine(dir, name.Replace('/', Path.DirectorySeparatorChar) + ".class"));
            ZipArchiveEntry e = entries[name];
            using (Stream s = e.Open())
            using (MemoryStream ms = new MemoryStream())
            {
                s.CopyTo(ms);
                return ms.ToArray();
            }
        }

        public void Dispose()
        {
            if (zip != null) zip.Dispose();
        }
    }

    public sealed class DumpResult
    {
        public int Classes;
        public List<string> Errors = new List<string>();
    }

    public static class Javap
    {
        public static string Disassemble(byte[] data, bool signaturesOnly)
        {
            return JavaClass.Parse(data).Render(signaturesOnly);
        }

        /// <summary>Wildcard (* and ?) match on internal names; dots in the pattern mean slashes.</summary>
        public static Regex Glob(string[] patterns)
        {
            List<string> parts = new List<string>();
            foreach (string p in patterns)
            {
                string q = p.Trim().Replace('\\', '/').Replace('.', '/');
                if (q.EndsWith("/class")) q = q.Substring(0, q.Length - 6);
                parts.Add(Regex.Escape(q).Replace("\\*", ".*").Replace("\\?", "."));
            }
            return new Regex("^(?:" + string.Join("|", parts.ToArray()) + ")$", RegexOptions.CultureInvariant);
        }

        /// <summary>
        /// Resolves a user-typed class name: full internal or dotted name, an inner class written with
        /// dots (zombie.Foo.Bar), or a bare simple name (IsoPlayer) matched in any package.
        /// </summary>
        public static List<string> Resolve(ClassSource source, string query)
        {
            List<string> hits = new List<string>();
            string q = query.Trim().Replace('\\', '/');
            if (q.EndsWith(".class")) q = q.Substring(0, q.Length - 6);
            HashSet<string> all = new HashSet<string>(source.Names, StringComparer.Ordinal);

            if (all.Contains(q)) { hits.Add(q); return hits; }
            string slashed = q.Replace('.', '/');
            if (all.Contains(slashed)) { hits.Add(slashed); return hits; }
            // zombie.Foo.Bar -> zombie/Foo$Bar, trying each dot from the right as a nesting dot
            char[] cs = slashed.ToCharArray();
            for (int i = cs.Length - 1; i >= 0; i--)
            {
                if (cs[i] != '/') continue;
                cs[i] = '$';
                string cand = new string(cs);
                if (all.Contains(cand)) { hits.Add(cand); return hits; }
            }
            // Partial name: IsoPlayer, characters.IsoPlayer, IsoGameCharacter.Location (any case)
            string dotted = q.Replace('/', '.').Replace('$', '.');
            foreach (string n in source.Names)
            {
                string d = n.Replace('/', '.').Replace('$', '.');
                if (string.Equals(d, dotted, StringComparison.OrdinalIgnoreCase) ||
                    d.EndsWith("." + dotted, StringComparison.OrdinalIgnoreCase)) hits.Add(n);
            }
            return hits;
        }

        /// <summary>
        /// Writes one .txt per matching class under outDir (mirroring packages) plus _index.txt.
        /// progress(done, total, name) is called every 250 classes.
        /// </summary>
        public static DumpResult DumpAll(ClassSource source, string outDir, string[] include, string[] exclude,
                                         bool signaturesOnly, Action<int, int, string> progress)
        {
            Regex inc = Glob(include);
            Regex exc = exclude != null && exclude.Length > 0 ? Glob(exclude) : null;
            List<string> todo = new List<string>();
            foreach (string n in source.Names)
            {
                if (n.EndsWith("module-info") || n.EndsWith("package-info")) continue;
                if (inc.IsMatch(n) && (exc == null || !exc.IsMatch(n))) todo.Add(n);
            }

            DumpResult result = new DumpResult();
            UTF8Encoding utf8 = new UTF8Encoding(false);
            StringBuilder index = new StringBuilder();
            for (int i = 0; i < todo.Count; i++)
            {
                string n = todo[i];
                if (progress != null && i % 250 == 0) progress(i, todo.Count, n);
                string text;
                try
                {
                    JavaClass c = JavaClass.Parse(source.Read(n));
                    text = c.Render(signaturesOnly);
                    index.Append(n).Append('\t').Append(c.HeaderLine()).Append('\n');
                }
                catch (Exception ex)
                {
                    result.Errors.Add(n + ": " + ex.Message);
                    text = "// FAILED to disassemble " + n + ": " + ex + "\n";
                }
                string file = Path.Combine(outDir, n.Replace('/', Path.DirectorySeparatorChar) + ".txt");
                Directory.CreateDirectory(Path.GetDirectoryName(file));
                File.WriteAllText(file, text, utf8);
                result.Classes++;
            }
            File.WriteAllText(Path.Combine(outDir, "_index.txt"), index.ToString(), utf8);
            return result;
        }
    }
}
