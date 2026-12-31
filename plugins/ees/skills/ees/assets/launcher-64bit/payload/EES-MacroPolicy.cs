// Reviewed inline EES macro grammar. No evaluation, reflection, file I/O or program execution.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

namespace EesMacro09 {
    public sealed class ArtifactUse {
        public string name; public string directive; public int line_number; public bool input;
    }
    public sealed class Validation {
        public string EquationText; public string ProgramText; public int BlockCount;
        public List<ArtifactUse> Uses = new List<ArtifactUse>();
        public List<string> Commands = new List<string>();
    }
    internal sealed class Token {
        public string Kind, Text, Value;
        public Token(string k, string t, string v) { Kind=k; Text=t; Value=v; }
    }
    internal sealed class Frame {
        public string Kind, Counter; public int Start, Begin; public bool HasElse;
        public List<string> Assignments=new List<string>(); public string Last;
    }
    public sealed class Parser {
        static readonly Regex Identifier=new Regex(@"^[A-Za-z_][A-Za-z0-9_]*\$?$", RegexOptions.CultureInvariant);
        static readonly Regex Binding=new Regex(@"^\{\{([A-Z][A-Z0-9_]*)\}\}$", RegexOptions.CultureInvariant);
        static readonly HashSet<string> Reserved=new HashSet<string>("ADDDIAGRAMINPUT ADDDIAGRAMLINE ADDDIAGRAMOUTPUT ADDDIAGRAMPICTURE ADDDIAGRAMTEXT ADDPLOTLINE ADDPLOTTEXT ALTERVALUES ARRAYS ASSIGN BEEP CALCULATIONTIME CALLMACRO CHECK CHECKBOX CLEARCLIPBOARD CLEARLOOKUPCOLUMN COMPILATIONTIME COPY COPYFILE DEFVARINFO DELAY DELETEDIAGRAMITEM DELETELOOKUP DELETELOOKUPCOLUMN DELETELOOKUPROWS DELETEPARAMETRIC DELETEPARAMETRICCOLUMN DELETEPARAMETRICROWS DELETEPARAMETRICRUNS DELETEPLOT DUPLICATELOOKUPTABLE DUPLICATEPARAMETRICTABLE DUPLICATEPLOT DUPLICATETABLE ELSE ENDIF EQNWINDOWTAB EXPORT EXPORTTEXT FONT GETDIRECTORY GETFIRSTFILE$ GETNEXTFILE$ GOTO HIDEWINDOW IF IMPORT IMPORTTEXT INCLUDE INPUT INSERTLOOKUPCOLUMN INSERTLOOKUPROWS INSERTPARAMETRICCOLUMN INSERTPARAMETRICRUNS LABEL LATEXPDF LOAD LOADLIB LOG LOGFILENAME LOGV LOOKUP LOOKUP$ LOOKUPCOLINFO MAXIMIZE MAXIMIZETABLE MESSAGEDIALOG MESSAGEWINDOW MINIMIZE MINIMIZETABLE MODIFYAXIS MODIFYPLOT NEW NEW3DPLOT NEWCONTOURPLOT NEWLOOKUP NEWPLOT NEWTABLE OPEN OPENLOOKUP OVERLAY3DPLOT OVERLAYPLOT PARAMETRIC PASTE PAUSE PRINT PRINTSETUP PROPPLOT QUIT RADIOBUTTON REFERENCE RENAMEFILE RENAMEPLOT REPEAT RESET RESETGUESSES RETRIEVEPARAMETRIC RETRIEVEPLOT RUN SAVE SAVEARRAYS SAVEINTEGRAL SAVELOOKUP SAVEPLOT SAVESOLUTION SAVETABLE SAVEVARINFO SETDIRECTORY SHOWWINDOW SOLVE SOLVETABLE SORT STOP STOPCRIT STOREPARAMETRIC STOREPLOT TABSTOPS UNCERTAINTY UNCERTAINTYTABLE UNITS UNTIL UPDATEDIAGRAM UPDATEGUESSES UPDATEPLOT VARINFO VECTORPLOT VECTORPLOT2D VECTORPLOT3D".Split(' '),StringComparer.OrdinalIgnoreCase);
        static readonly HashSet<string> Functions=new HashSet<string>(new string[]{"ABS","ACOS","ASIN","ATAN","ATAN2","COS","SIN","TAN","COSH","SINH","TANH","EXP","LN","LOG10","SQRT","MIN","MAX","TRUNC","ROUND","MOD","GETDIAGRAMATTRIBUTE"},StringComparer.OrdinalIgnoreCase);
        static readonly HashSet<string> ForbiddenValues=new HashSet<string>(new string[]{"GETDIRECTORY$","GETFIRSTFILE$","GETNEXTFILE$","CALLMACRO","RUN","INCLUDE","EXCEL","MATLAB","SERIAL","WORD","CLIPBOARD"},StringComparer.OrdinalIgnoreCase);
        readonly Validation result=new Validation();
        readonly Dictionary<string,string> strings=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        readonly Dictionary<string,double> constants=new Dictionary<string,double>(StringComparer.OrdinalIgnoreCase);
        readonly List<Frame> frames=new List<Frame>();
        readonly List<string> statements=new List<string>();
        int line; string phase; string previous=""; int expanded=0; double waited=0; double tableCells=0; int tables=0,graphics=0;

        static void Fail(string s) { throw new InvalidOperationException("Inline macro policy: "+s); }
        static string Upper(string s) { return s.ToUpperInvariant(); }
        static bool Eq(string a,string b) { return String.Equals(a,b,StringComparison.OrdinalIgnoreCase); }
        public static Validation Validate(string text) { return new Parser().Parse(text); }

        // EES comments are stripped before either the macro parser or legacy directive policy sees text.
        // Single-quoted strings, including doubled quote escapes, are retained byte for byte.
        static string Clean(string text) {
            StringBuilder b=new StringBuilder(); int state=0;
            for(int i=0;i<text.Length;i++) {
                char c=text[i],next=i+1<text.Length?text[i+1]:'\0';
                if(c=='\r') { if(next=='\n')continue; c='\n'; }
                if((Char.IsControl(c) && c!='\n' && c!='\t') || c=='\u2028' || c=='\u2029' || Char.IsSurrogate(c))Fail("control characters and Unicode line separators are not supported.");
                if(state==1) {
                    if(c=='\n')Fail("multiline quoted strings are not supported.");
                    b.Append(c);
                    if(c=='\'') { if(next=='\'') { b.Append(next);i++; } else state=0; }
                } else if(state==2) {
                    if(c=='{')Fail("nested brace comments are ambiguous and are not supported.");
                    if(c=='}')state=0;
                    b.Append(c=='\n'?'\n':' ');
                } else if(state==3) {
                    if(c=='"')state=0;
                    b.Append(c=='\n'?'\n':' ');
                } else if(state==4) {
                    if(c=='\n')state=0;
                    b.Append(c=='\n'?'\n':' ');
                } else if(c=='\'') {state=1;b.Append(c);}
                else if(c=='{') {state=2;b.Append(' ');}
                else if(c=='}')Fail("unmatched comment terminator.");
                else if(c=='"') {state=3;b.Append(' ');}
                else if(c=='/' && next=='/') {state=4;b.Append("  ");i++;}
                else b.Append(c);
            }
            if(state==1 || state==2 || state==3)Fail("unterminated string or comment.");
            return b.ToString();
        }
        static string MaskStrings(string s) {
            return Regex.Replace(s,@"'(?:[^']|'')*'",delegate(Match m){return new string(' ',m.Length);});
        }
        Validation Parse(string text) {
            if(text==null || text.Length>2000000)Fail("program is empty or exceeds the size limit.");
            string clean=Clean(text); string[] lines=clean.Split('\n');
            StringBuilder equation=new StringBuilder(),program=new StringBuilder(); bool inside=false; HashSet<string> phases=new HashSet<string>();
            for(int i=0;i<lines.Length;i++) {
                line=i+1; string s=lines[i].Trim(),mask=MaskStrings(s);
                Match start=Regex.Match(mask,@"^\$(RunMacroBefore|RunMacroAfter)\b",RegexOptions.IgnoreCase);
                if(start.Success) {
                    if(inside || !Regex.IsMatch(s,@"^\$(RunMacroBefore|RunMacroAfter)$",RegexOptions.IgnoreCase))Fail("line "+line+": only stand-alone inline headers are accepted; no files, named macros, /A or nested blocks.");
                    inside=true;phase=Upper(start.Groups[1].Value);result.BlockCount++;
                    if(result.BlockCount>2||!phases.Add(phase))Fail("only one Before and one After block are accepted.");
                    frames.Clear();previous="";strings.Clear();constants.Clear();
                    equation.Append('\n');program.AppendLine(lines[i]);
                    // The runner anchors EES working files and implicit diagnostics inside its private run directory.
                    // EES default macro trace remains inside the private run directory.
                    continue;
                }
                if(Regex.IsMatch(mask,@"^\$EndMacro\b",RegexOptions.IgnoreCase)) {
                    if(!inside || !Eq(s,"$EndMacro") || frames.Count!=0)Fail("line "+line+": unmatched/malformed $EndMacro or unclosed control structure.");
                    inside=false;equation.Append('\n');program.AppendLine(lines[i]);continue;
                }
                if(Regex.IsMatch(mask,@"\$(?:RunMacro|EndMacro)",RegexOptions.IgnoreCase))Fail("line "+line+": macro directives must be exact, stand-alone statements.");
                if(inside) {
                    if(s.Length>0)Statement(s);
                    equation.Append('\n');program.AppendLine(lines[i]);
                } else {equation.AppendLine(lines[i]);program.AppendLine(lines[i]);}
            }
            if(inside)Fail("missing $EndMacro.");
            result.EquationText=equation.ToString();result.ProgramText=program.ToString();return result;
        }
        static List<Token> Lex(string s) {
            if(s.Length>4096)Fail("macro statement exceeds 4096 characters.");
            List<Token> t=new List<Token>(); int p=0;
            while(p<s.Length) {
                if(t.Count>=512)Fail("statement token limit exceeded.");
                if(Char.IsWhiteSpace(s[p])) {p++;continue;}
                int begin=p; char c=s[p];
                if(c=='\'') {
                    StringBuilder value=new StringBuilder();p++;bool done=false;
                    while(p<s.Length) {
                        if(s[p]=='\'') {if(p+1<s.Length && s[p+1]=='\'')Fail("doubled quote escapes in inline macros have not been validated; use a plain literal.");p++;done=true;break;}
                        else value.Append(s[p++]);
                    }
                    if(!done)Fail("unterminated macro string.");
                    t.Add(new Token("str",s.Substring(begin,p-begin),value.ToString()));continue;
                }
                Match n=Regex.Match(s.Substring(p),@"^(?:[0-9]+(?:\.(?!\.)[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?");
                if(n.Success){t.Add(new Token("num",n.Value,n.Value));p+=n.Length;continue;}
                Match id=Regex.Match(s.Substring(p),@"^[A-Za-z_][A-Za-z0-9_]*(?:\$|#)?");
                if(id.Success){t.Add(new Token("id",id.Value,id.Value));p+=id.Length;continue;}
                string pair=p+1<s.Length?s.Substring(p,2):"";
                if(pair=="<=" || pair==">=" || pair=="<>" || pair=="..") {t.Add(new Token("op",pair,pair));p+=2;continue;}
                if("=<>+-*/^(),[]".IndexOf(c)>=0){t.Add(new Token("op",c.ToString(),c.ToString()));p++;continue;}
                Fail("unsupported character or statement separator '"+c+"'.");
            }
            if(t.Count>512)Fail("statement token limit exceeded.");return t;
        }
        static string Join(List<Token> t) { StringBuilder b=new StringBuilder();foreach(Token x in t)b.Append(x.Text);return b.ToString(); }
        static List<Token> Slice(List<Token> t,int a,int b) {return t.GetRange(a,b-a);}
        static bool Is(List<Token> t,int i,string value) {return i<t.Count && Eq(t[i].Value,value);}
        static int TopIndex(List<Token> t,string value,int begin) {
            int depth=0;
            for(int i=begin;i<t.Count;i++){if(depth==0 && Eq(t[i].Value,value))return i;if(t[i].Text=="("||t[i].Text=="[")depth++;if(t[i].Text==")"||t[i].Text=="]")depth--;if(depth<0)Fail("unbalanced expression.");}
            return -1;
        }
        sealed class Expr {
            readonly List<Token> t; int p; readonly bool stringsAllowed;
            public Expr(List<Token> tokens,bool allowStrings) {t=tokens;stringsAllowed=allowStrings;}
            public void All(){if(t.Count==0)Fail("missing expression.");Binary(0);if(p!=t.Count)Fail("unexpected expression token '"+t[p].Text+"'.");}
            static int Priority(string op) {switch(Upper(op)){case "OR":return 1;case "AND":return 2;case "=":case "<>":case "<":case ">":case "<=":case ">=":return 3;case "+":case "-":return 4;case "*":case "/":return 5;case "^":return 6;default:return -1;}}
            void Binary(int min){Atom();while(p<t.Count){int q=Priority(t[p].Value);if(q<min)break;string op=t[p++].Text;Binary(q+(op=="^"?0:1));}}
            void Atom(){
                if(p>=t.Count)Fail("incomplete expression.");Token x=t[p++];
                if(x.Text=="+"||x.Text=="-"){Atom();return;}
                if(x.Text=="("){Binary(0);Require(")");return;}
                if(x.Kind=="num") { double value;if(!Double.TryParse(x.Value,NumberStyles.Float,CultureInfo.InvariantCulture,out value)||Double.IsNaN(value)||Double.IsInfinity(value))Fail("non-finite numeric literal.");return;}
                if(x.Kind=="str"){if(!stringsAllowed)Fail("a string is not valid here.");if(x.Value.Contains("{{"))Fail("artifact placeholders are only legal filename arguments.");return;}
                if(x.Kind!="id"||ForbiddenValues.Contains(x.Value))Fail("unreviewed expression value '"+x.Text+"'.");
                if(p<t.Count && t[p].Text=="(") {
                    if(!Functions.Contains(x.Value))Fail("unreviewed macro function '"+x.Text+"'.");p++;
                    if(Eq(x.Value,"GETDIAGRAMATTRIBUTE")) {
                        if(p>=t.Count||t[p].Kind!="str"||!Regex.IsMatch(t[p].Value,@"^[A-Za-z][A-Za-z0-9_]*\.(left|top|width|height|angle|hide|checked)$",RegexOptions.IgnoreCase))Fail("GetDiagramAttribute needs a literal named-object attribute.");p++;Require(")");
                    } else {Binary(0);while(p<t.Count&&t[p].Text==","){p++;Binary(0);}Require(")");}
                }
                if(p<t.Count&&t[p].Text=="["){p++;Binary(0);Require("]");}
            }
            void Require(string token){if(p>=t.Count||t[p].Text!=token)Fail("unbalanced expression; expected '"+token+"'.");p++;}
        }
        static void Expression(List<Token> t,bool allowStrings){new Expr(t,allowStrings).All();}
        string TextValue(List<Token> t,bool objectName) {
            string s=null;
            if(t.Count==1&&t[0].Kind=="str")s=t[0].Value;
            else if(t.Count==1&&t[0].Kind=="id"&&strings.ContainsKey(t[0].Value))s=strings[t[0].Value];
            if(s==null||s.Length>4096||s.Contains("{{"))Fail("a literal or statically assigned string is required.");
            if(objectName&&!Regex.IsMatch(s,@"^[A-Za-z][A-Za-z0-9_]{0,63}$"))Fail("Diagram names must be simple literal identifiers.");
            return s;
        }
        static bool Variable(List<Token> t) {
            if(t.Count==0||t[0].Kind!="id"||!Identifier.IsMatch(t[0].Value)||ForbiddenValues.Contains(t[0].Value))return false;
            if(t.Count==1)return true;
            if(t.Count<4||t[1].Text!="["||t[t.Count-1].Text!="]")return false;
            Expression(Slice(t,2,t.Count-1),false);return true;
        }
        double Constant(List<Token> t,double low,double high) {
            string s=Join(t);double n;
            if(!Double.TryParse(s,NumberStyles.Float,CultureInfo.InvariantCulture,out n)) {
                if(t.Count!=1 || !constants.TryGetValue(t[0].Value,out n))Fail("bounded dimensions require a numeric literal or literal-assigned constant.");
            }
            if(Double.IsNaN(n)||Double.IsInfinity(n)||n<low||n>high)Fail("numeric option is outside its reviewed range.");return n;
        }
        void File(List<Token> t,string directive,bool input) {
            foreach(Frame f in frames)if(f.Kind=="REPEAT")Fail("file commands cannot execute inside loops.");
            if(t.Count!=1||t[0].Kind!="str")Fail("file commands require a complete single-quoted artifact binding.");
            Match m=Binding.Match(t[0].Value);if(!m.Success||m.Groups[1].Value=="OUTPUT_FILE")Fail("file commands require a declared artifact placeholder; the primary export stays on $Export/$ExportText.");
            result.Uses.Add(new ArtifactUse{name=m.Groups[1].Value,directive=directive,line_number=line,input=input});
        }
        Dictionary<string,List<Token>> Options(List<Token> t,int begin,string allowed,string required,string flags) {
            HashSet<string> keys=new HashSet<string>(allowed.Split(' '),StringComparer.OrdinalIgnoreCase),flagset=new HashSet<string>(flags.Split(' '),StringComparer.OrdinalIgnoreCase);
            Dictionary<string,List<Token>> values=new Dictionary<string,List<Token>>(StringComparer.OrdinalIgnoreCase);int p=begin;
            while(p<t.Count) {
                if(t[p].Kind!="id")Fail("expected a named option.");string key=Upper(t[p++].Value);
                if(values.ContainsKey(key))Fail("duplicate option "+key+".");
                if(p>=t.Count||t[p].Text!="=") {
                    if(!flagset.Contains(key))Fail("unknown option "+key+".");values[key]=new List<Token>();continue;
                }
                if(!keys.Contains(key))Fail("unknown option "+key+".");p++;int start=p,depth=0;
                while(p<t.Count) {
                    if(depth==0 && p>start && t[p].Kind=="id" && (Is(t,p+1,"=")||flagset.Contains(t[p].Value)))break;
                    if(t[p].Text=="("||t[p].Text=="[")depth++;
                    if(t[p].Text==")"||t[p].Text=="]")depth--;
                    if(depth<0)Fail("unbalanced option value.");p++;
                }
                if(start==p||depth!=0)Fail("missing or unbalanced option value.");values[key]=Slice(t,start,p);
            }
            foreach(string key in required.Split(' '))if(key.Length>0&&!values.ContainsKey(key))Fail("missing required option "+key+".");
            return values;
        }
        void NumericOptions(Dictionary<string,List<Token>> o,string special) {
            HashSet<string> skip=new HashSet<string>(special.Split(' '),StringComparer.OrdinalIgnoreCase);
            foreach(KeyValuePair<string,List<Token>> item in o)if(!skip.Contains(item.Key)&&item.Value.Count>0)Expression(item.Value,false);
        }
        void Diagram(List<Token> t,string cmd) {
            string common="NAME X Y LEFT TOP SIZE FONT STYLE COLOR";
            string allowed=common,required="NAME";
            if(cmd=="ADDDIAGRAMTEXT"){allowed+=" TEXT ORIENTATION";required+=" TEXT";}
            if(cmd=="ADDDIAGRAMINPUT"||cmd=="ADDDIAGRAMOUTPUT"){allowed+=" VARIABLE SHOWVARUNITS SHOWVARNAME";required+=" VARIABLE";}
            if(cmd=="ADDDIAGRAMOUTPUT")allowed+=" ORIENTATION";
            if(cmd=="ADDDIAGRAMPICTURE"){allowed="NAME FILENAME X Y LEFT TOP SCALE";required+=" FILENAME";}
            if(cmd=="ADDDIAGRAMLINE"){allowed="NAME X1 Y1 X2 Y2 X1P Y1P X2P Y2P LINETYPE ARROWTYPE ARROWSIZE";required="NAME";}
            if(cmd=="DELETEDIAGRAMITEM"){allowed="NAME";required="NAME";}
            Dictionary<string,List<Token>> o=Options(t,1,allowed,required,"");TextValue(o["NAME"],true);
            if(o.ContainsKey("TEXT"))TextValue(o["TEXT"],false);
            if(o.ContainsKey("VARIABLE")&&!Variable(o["VARIABLE"]))Fail("VARIABLE must be an EES variable reference.");
            if(o.ContainsKey("FILENAME"))File(o["FILENAME"],"MACRO_ADDDIAGRAMPICTURE",true);
            foreach(string key in new string[]{"COLOR","STYLE","LINETYPE"})if(o.ContainsKey(key)) {
                double code;
                if(key=="LINETYPE"&&Double.TryParse(Join(o[key]),NumberStyles.Float,CultureInfo.InvariantCulture,out code)){code=Constant(o[key],0,9);if(code!=Math.Truncate(code))Fail("line type must be an integer.");}
                else EnumValue(o[key],key=="COLOR"?"BLACK BLUE RED GREEN PURPLE MAROON YELLOW LIME OLIVE AQUA GRAY FUCHSIA NAVY TEAL SILVER ORANGE WHITE":key=="STYLE"?"PLAIN BOLD ITALIC UNDERLINE":"NONE SOLID SOLID2 DOTTED DASHED DOTTED2 DASHED2 DASHDOT DASHDOT2 SOLID3");
            }
            foreach(string key in new string[]{"SHOWVARUNITS","SHOWVARNAME"})if(o.ContainsKey(key))EnumValue(o[key],"TRUE FALSE 0 1");
            NumericOptions(o,"NAME TEXT VARIABLE FILENAME COLOR STYLE LINETYPE SHOWVARUNITS SHOWVARNAME");
            foreach(string key in new string[]{"SIZE","FONT","ARROWTYPE","ARROWSIZE","SCALE"})if(o.ContainsKey(key))Constant(o[key],key=="FONT"||key=="ARROWTYPE"?0:1,key=="FONT"?7:key=="ARROWTYPE"?4:key=="ARROWSIZE"?10:key=="SCALE"?1000:256);
            foreach(string key in new string[]{"FONT","ARROWTYPE","ARROWSIZE"})if(o.ContainsKey(key)){double n=Constant(o[key],0,256);if(n!=Math.Truncate(n))Fail(key+" must be an integer.");}
            bool norm=o.ContainsKey("X")||o.ContainsKey("Y"),pixel=o.ContainsKey("LEFT")||o.ContainsKey("TOP");if(norm&&pixel)Fail("choose normalized or pixel coordinates, not both.");
            if(cmd=="ADDDIAGRAMLINE") {
                bool a=o.ContainsKey("X1")||o.ContainsKey("Y1")||o.ContainsKey("X2")||o.ContainsKey("Y2"),b=o.ContainsKey("X1P")||o.ContainsKey("Y1P")||o.ContainsKey("X2P")||o.ContainsKey("Y2P");
                if(a==b)Fail("provide one complete line coordinate system.");foreach(string key in (a?"X1 Y1 X2 Y2":"X1P Y1P X2P Y2P").Split(' '))if(!o.ContainsKey(key))Fail("incomplete line coordinates.");
            }
        }
        void EnumValue(List<Token> t,string allowed) {
            string s=t.Count==1&&t[0].Kind=="str"?t[0].Value:Join(t);if(t.Count==1&&strings.ContainsKey(t[0].Value))s=strings[t[0].Value];
            foreach(string a in allowed.Split(' '))if(Eq(s,a))return;Fail("unsupported enumerated value '"+s+"'.");
        }

        string MemoryName(List<Token> t) {
            string n=TextValue(t,false);if(!Regex.IsMatch(n,@"^[A-Za-z][A-Za-z0-9_ -]{0,63}$"))Fail("only literal in-memory table/plot names are accepted.");return n;
        }
        void Rows(List<Token> t) {
            int p=TopIndex(t,"..",0);if(p<0)Fail("Rows requires an explicit first..last range.");
            double a=Constant(Slice(t,0,p),1,10000),b=Constant(Slice(t,p+1,t.Count),1,10000);
            if(a!=Math.Truncate(a)||b!=Math.Truncate(b)||b<a||b-a>999)Fail("invalid or oversized row range.");
        }
        void Assignment(List<Token> t) {
            int p=TopIndex(t,"=",0);if(p<1||!Variable(Slice(t,0,p)))Fail("invalid assignment target.");
            string target=Join(Slice(t,0,p));if(Reserved.Contains(t[0].Value))Fail("a macro keyword cannot be an assignment target.");List<Token> value=Slice(t,p+1,t.Count);
            foreach(Frame f in frames)if(f.Kind=="REPEAT")f.Assignments.Add(target);
            strings.Remove(target);constants.Remove(target);
            if(target.EndsWith("$",StringComparison.Ordinal))strings[target]=TextValue(value,false);
            else {
                // Unit suffixes are literal labels, never executable expressions.
                int u=TopIndex(value,"[",0);
                if(u>0&&u<=2&&value[u-1].Kind=="num"&&value[value.Count-1].Text=="]") {
                    string label=Join(Slice(value,u+1,value.Count-1));
                    if(!Regex.IsMatch(label,@"^[A-Za-z0-9_/*^()+-]{1,64}$"))Fail("invalid unit label.");value=Slice(value,0,u);
                }
                if(!(value.Count==1&&(Is(value,0,"CalculationTime")||Is(value,0,"CompilationTime"))))Expression(value,false);
                double n;if(Double.TryParse(Join(value),NumberStyles.Float,CultureInfo.InvariantCulture,out n)&&!Double.IsInfinity(n)&&!Double.IsNaN(n))constants[target]=n;
            }
        }
        void Statement(string s) {
            if(++expanded>10000)Fail("expanded statement limit exceeded.");
            List<Token> t=Lex(s);if(t.Count==0)return;if(t[0].Kind!="id")Fail("a command or assignment is required.");
            string cmd=Upper(t[0].Value);
            bool construct=cmd=="NEWLOOKUP"||cmd=="NEWTABLE"||cmd=="NEWPLOT"||cmd=="ADDPLOTTEXT"||cmd=="ADDPLOTLINE"||cmd=="ADDDIAGRAMTEXT"||cmd=="ADDDIAGRAMINPUT"||cmd=="ADDDIAGRAMOUTPUT"||cmd=="ADDDIAGRAMLINE"||cmd=="ADDDIAGRAMPICTURE";
            if(construct){foreach(Frame f in frames)if(f.Kind=="REPEAT")Fail("create document objects once, outside loops; loops may populate numerical data.");if(cmd!="NEWLOOKUP"&&cmd!="NEWTABLE"&&++graphics>128)Fail("document graphics budget exceeded.");}
            bool assigned=cmd=="ASSIGN"||(t.Count>1&&Is(t,1,"="))||(t.Count>1&&Is(t,1,"[")&&cmd!="LOOKUP"&&cmd!="LOOKUP$"&&cmd!="PARAMETRIC");
            result.Commands.Add(assigned?"ASSIGN":cmd);
            if(cmd=="IF") {
                int then=TopIndex(t,"THEN",1);if(then<2)Fail("IF requires a condition and THEN.");Expression(Slice(t,1,then),true);
                if(then!=t.Count-1)Fail("use multiline IF/ELSE/ENDIF; inline branches are ambiguous.");
                foreach(Frame f in frames)if(f.Kind=="IF")Fail("nested multiline IF is not supported by EES.");
                frames.Add(new Frame{Kind="IF",Start=line});strings.Clear();constants.Clear();
            } else if(cmd=="ELSE"||cmd=="ENDIF") {
                if(t.Count!=1||frames.Count==0||frames[frames.Count-1].Kind!="IF")Fail("unmatched conditional boundary.");Frame f=frames[frames.Count-1];
                if(cmd=="ELSE"){if(f.HasElse)Fail("duplicate ELSE.");f.HasElse=true;}else frames.RemoveAt(frames.Count-1);
                strings.Clear();constants.Clear();
            } else if(cmd=="REPEAT") {
                if(t.Count!=1||frames.Count>=8)Fail("invalid REPEAT or nesting limit exceeded.");
                foreach(Frame existing in frames)if(existing.Kind=="REPEAT")Fail("nested loops are not supported; keep the expanded work bound explicit.");
                Match m=Regex.Match(previous,@"^(?:Assign\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(-?[0-9]+)$",RegexOptions.IgnoreCase);
                int begin=0;if(!m.Success||!Int32.TryParse(m.Groups[2].Value,out begin)||Math.Abs((long)begin)>1000000)Fail("REPEAT needs an immediately preceding literal integer counter initialization.");
                frames.Add(new Frame{Kind="REPEAT",Counter=m.Groups[1].Value,Begin=begin,Start=line});
            } else if(cmd=="UNTIL") {
                Expression(Slice(t,1,t.Count),false);
                if(frames.Count==0||frames[frames.Count-1].Kind!="REPEAT")Fail("unmatched UNTIL.");Frame f=frames[frames.Count-1];
                Match inc=Regex.Match(f.Last??"",@"^(?:Assign\s+)?"+Regex.Escape(f.Counter)+@"\s*=\s*"+Regex.Escape(f.Counter)+@"\s*([+-])\s*1$",RegexOptions.IgnoreCase);
                Match end=Regex.Match(s,@"^UNTIL\s*\(?\s*"+Regex.Escape(f.Counter)+@"\s*(>=|<=)\s*(-?[0-9]+)\s*\)?$",RegexOptions.IgnoreCase);
                int bound=0;if(!inc.Success||!end.Success||!Int32.TryParse(end.Groups[2].Value,out bound))Fail("only a canonical bounded counter loop is accepted.");
                int step=inc.Groups[1].Value=="+"?1:-1,count=0;foreach(string a in f.Assignments)if(Eq(a,f.Counter))count++;
                long iterations=((long)bound-f.Begin)*step;
                if(count!=1||iterations<1||iterations>1000||(step==1?end.Groups[1].Value!=">=":end.Groups[1].Value!="<="))Fail("loop must terminate in 1..1000 unconditional unit steps.");
                expanded+=(int)iterations*(line-f.Start);if(expanded>10000)Fail("expanded loop limit exceeded.");frames.RemoveAt(frames.Count-1);strings.Clear();constants.Clear();
            } else if(cmd=="ASSIGN")Assignment(Slice(t,1,t.Count));
            else if((t.Count>1&&Is(t,1,"="))||(t.Count>1&&Is(t,1,"[")&&cmd!="LOOKUP"&&cmd!="LOOKUP$"&&cmd!="PARAMETRIC"))Assignment(t);
            else if(cmd=="ADDDIAGRAMTEXT"||cmd=="ADDDIAGRAMINPUT"||cmd=="ADDDIAGRAMOUTPUT"||cmd=="ADDDIAGRAMPICTURE"||cmd=="ADDDIAGRAMLINE"||cmd=="DELETEDIAGRAMITEM")Diagram(t,cmd);
            else if(cmd=="SHOWWINDOW"||cmd=="HIDEWINDOW") {
                if(t.Count<2||t[1].Kind!="id"||!Regex.IsMatch(Upper(t[1].Value),@"^(EES|EQUATIONS|FORMATTED|FORMAT|SOLUTION|RESIDUALS|ARRAYS|PARAMETRIC|LOOKUP|INTEGRAL|INTEGRALS|PLOT|DIAGRAM|PROGRESS)$"))Fail("unreviewed window target.");
                int p=2;if(p<t.Count&&t[p].Kind=="str"){MemoryName(Slice(t,p,p+1));p++;}
                Dictionary<string,List<Token>> o=Options(t,p,cmd=="SHOWWINDOW"?"LEFT TOP WIDTH HEIGHT":"","","");
                foreach(List<Token> v in o.Values){int end=v.Count;if(end>1&&v[end-1].Kind=="id"&&Regex.IsMatch(v[end-1].Value,@"^(in|cm|px)$",RegexOptions.IgnoreCase))end--;Constant(Slice(v,0,end),0,10000);}
            } else if(cmd=="VARINFO") {
                int p=2;if(t.Count<3||!Variable(Slice(t,1,2)))Fail("VarInfo requires a scalar variable and named options.");
                Dictionary<string,List<Token>> o=Options(t,p,"LOWER UPPER GUESS UNITS ALTUNITS DISPLAY STYLE KEY","","");
                foreach(string key in o.Keys){if(key=="LOWER"||key=="UPPER"||key=="GUESS")Expression(o[key],false);else if(key=="STYLE")EnumValue(o[key],"PLAIN BOLD ITALIC UNDERLINE BOXED");else if(key=="DISPLAY"){if(!Regex.IsMatch(Join(o[key]),@"^[AFE][0-9]{1,2}$",RegexOptions.IgnoreCase))Fail("invalid display format.");}else TextValue(o[key],false);}
            } else if(cmd=="CHECK"||cmd=="UPDATEDIAGRAM"||cmd=="RESETGUESSES"||cmd=="UPDATEGUESSES") {
                foreach(Frame f in frames)if(f.Kind=="REPEAT")Fail("commands that recompile or reset state cannot execute inside loops.");
                if(t.Count!=1)Fail(cmd+" accepts no arguments in this policy.");
            } else if(cmd=="PAUSE"||cmd=="DELAY") {
                foreach(Frame f in frames)if(f.Kind=="REPEAT")Fail("wait commands cannot execute inside loops.");
                double seconds=Constant(Slice(t,1,t.Count),0,cmd=="PAUSE"?10:10000000)/(cmd=="PAUSE"?1:1000000);
                waited+=seconds;if(waited>10)Fail("the total declared native wait budget exceeds 10 seconds.");
            } else if(cmd=="LOGFILENAME") {if(t.Count!=1)Fail("only blank LogFileName is supported.");}
            else if(cmd=="SAVE") {if(t.Count!=2)Fail("Save requires exactly one bound native output.");File(Slice(t,1,2),"MACRO_SAVE",false);}
            else if(cmd=="EXPORT"||cmd=="EXPORTTEXT") {
                int p=1;HashSet<string> flags=new HashSet<string>();
                while(Is(t,p,"/")){if(p+1>=t.Count||!Regex.IsMatch(Upper(t[p+1].Value),@"^(H|V|U|N)$")||!flags.Add(Upper(t[p+1].Value)))Fail("only unique /H /V /U /N export flags are supported; append and clipboard forms are prohibited.");p+=2;}
                if(p>=t.Count)Fail("Export needs a bound filename.");File(Slice(t,p,p+1),"MACRO_"+cmd,false);p++;
                int count=0;while(p<t.Count){int begin=p;if(t[p].Kind!="id")Fail("Export needs explicit variable references.");p++;
                    if(Is(t,p,"[")){int depth=0;do {if(Is(t,p,"["))depth++;if(Is(t,p,"]"))depth--;p++;}while(p<t.Count&&depth>0);if(depth!=0)Fail("unclosed export index.");}
                    List<Token> v=Slice(t,begin,p);if(!Variable(v)||(cmd=="EXPORTTEXT"&&!v[0].Value.EndsWith("$",StringComparison.Ordinal)))Fail("invalid export variable.");
                    if(++count>128)Fail("too many exported variables.");if(Is(t,p,",")){p++;if(p==t.Count)Fail("trailing export comma.");}
                }
                if(count==0)Fail("Export needs at least one explicit variable.");
            }
            else if(cmd=="SAVEPLOT"||cmd=="SAVELOOKUP"||cmd=="SAVETABLE"||cmd=="SAVEARRAYS"||cmd=="SAVEINTEGRAL") {
                if(t.Count<3)Fail("a literal table/plot name and bound output are required.");MemoryName(Slice(t,1,2));File(Slice(t,2,3),"MACRO_"+cmd,false);
                int p=3;while(p<t.Count){if(!Is(t,p,"/")||p+1>=t.Count||!Regex.IsMatch(Upper(t[p+1].Value),@"^(T|N|E)$"))Fail("only /T /N /E save flags are allowed; append is prohibited.");p+=2;}
                if(cmd=="SAVEPLOT"&&t.Count!=3)Fail("SavePlot accepts no flags.");
            } else if(cmd=="SAVESOLUTION"||cmd=="SAVEVARINFO") {if(t.Count!=2)Fail("one bound output is required.");File(Slice(t,1,2),"MACRO_"+cmd,false);}
            else if(cmd=="LOOKUPCOLINFO") {
                if(t.Count<4||t.Count>5)Fail("LookupColInfo needs a table, literal column, label and optional format.");MemoryName(Slice(t,1,2));double column=Constant(Slice(t,2,3),1,256);if(column!=Math.Truncate(column))Fail("column number must be an integer.");TextValue(Slice(t,3,4),false);
                if(t.Count==5&&!Regex.IsMatch(t[4].Value,@"^[AFETDdS][0-9]$"))Fail("invalid column format.");
            }
            else if(cmd=="NEWLOOKUP"||cmd=="NEWTABLE") {
                if(t.Count<6)Fail("table creation requires a literal name and bounded dimensions.");MemoryName(Slice(t,1,2));
                double cells;
                if(cmd=="NEWLOOKUP"){Dictionary<string,List<Token>> o=Options(t,2,"ROWS COLS","ROWS COLS","");foreach(List<Token> v in o.Values){double n=Constant(v,1,10000);if(n!=Math.Truncate(n))Fail("integer dimensions required.");}Constant(o["COLS"],1,256);cells=Constant(o["ROWS"],1,10000)*Constant(o["COLS"],1,256);}
                else {if(!Is(t,2,"Rows")||!Is(t,3,"="))Fail("NewTable needs literal Rows before its variable list.");double rows=Constant(Slice(t,4,5),1,1000);if(rows!=Math.Truncate(rows))Fail("integer rows required.");for(int p=5;p<t.Count;p++)if(!Variable(Slice(t,p,p+1)))Fail("invalid table variable.");cells=rows*(t.Count-5);}
                tableCells+=cells;if(cells>250000||tableCells>1000000||++tables>16)Fail("table allocation exceeds the reviewed document budget.");
            } else if(cmd=="LOOKUP"||cmd=="LOOKUP$"||cmd=="PARAMETRIC") {
                // Explicit in-memory table indexing; never an implicit filename.
                if(t.Count<10||!Is(t,1,"[")||!Is(t,3,","))Fail("invalid table cell assignment.");MemoryName(Slice(t,2,3));int comma=TopIndex(Slice(t,4,t.Count),",",0)+4;
                int close=t.FindIndex(comma+1,delegate(Token x){return x.Text=="]";});if(comma<4||close<0||!Is(t,close+1,"="))Fail("invalid table cell address.");
                Expression(Slice(t,4,comma),false);if(t[comma+1].Kind=="str")MemoryName(Slice(t,comma+1,close));else Expression(Slice(t,comma+1,close),false);
                if(cmd=="LOOKUP$")TextValue(Slice(t,close+2,t.Count),false);else Expression(Slice(t,close+2,t.Count),false);
            } else if(cmd=="NEWPLOT"||cmd=="MODIFYPLOT"||cmd=="MODIFYAXIS"||cmd=="ADDPLOTTEXT"||cmd=="ADDPLOTLINE")Plot(cmd,t);
            else Fail("line "+line+": command '"+t[0].Text+"' is unknown, prohibited, or outside its reviewed syntax.");
            foreach(Frame f in frames)if(f.Kind=="REPEAT"&&cmd!="REPEAT"&&cmd!="UNTIL")f.Last=s;
            previous=s;
        }
        void Plot(string cmd,List<Token> t) {
            string keys,required="NAME";int begin=1;
            if(cmd=="NEWPLOT"){keys="NAME TABLE X Y ROWS LINESTYLE SYMBOL SYMBOLSIZE COLOR LEGEND XAXISLABEL YAXISLABEL XSCALE YSCALE";required="NAME TABLE X Y ROWS";}
            else if(cmd=="MODIFYPLOT")keys="NAME PLOTNO LINESTYLE COLOR SYMBOL SYMBOLSIZE SYMBOLEVERY AUTOUPDATE POSITION GRIDCOLOR TOOLBAR";
            else if(cmd=="MODIFYAXIS"){if(t.Count<2||!Regex.IsMatch(Upper(t[1].Value),@"^(X|Y|X2|Y2)$"))Fail("invalid plot axis.");begin=2;keys="NAME MIN MAX AUTOSCALE INT GRIDS TICKS TICKS239 SHOWSCALE SIZE STYLE FORMAT COLOR";}
            else if(cmd=="ADDPLOTTEXT")keys="NAME X Y LEFT TOP TEXT VARIABLE SIZE STYLE COLOR LEGEND ORIENTATION OPAQUE";
            else keys="NAME X1 Y1 X2 Y2 X1P Y1P X2P Y2P LINETYPE COLOR ARROWTYPE ARROWSIZE";
            Dictionary<string,List<Token>> o=Options(t,begin,keys,required,cmd=="NEWPLOT"?"ERRORBARS POINTLABELS CONNECTLASTTOFIRST AUTOUPDATE XGRIDLINES YGRIDLINES":cmd=="MODIFYAXIS"?"LINEAR LOG":"");
            foreach(string key in o.Keys){List<Token> v=o[key];if(v.Count==0)continue;
                if(key=="NAME"||key=="TABLE") {if(key=="TABLE"&&v.Count==1&&Regex.IsMatch(Upper(v[0].Value),@"^(PAR[1-9][0-9]*|LOOK[1-9][0-9]*|ARR[1-9][0-9]*|INT)$"))continue;MemoryName(v);}
                else if(key=="ROWS")Rows(v);
                else if(key=="X"||key=="Y"||key=="VARIABLE"){if(cmd=="NEWPLOT"||key=="VARIABLE"){if(!Variable(v))Fail("plot variable required.");}else Expression(v,false);}
                else if(key=="TEXT"||key=="LEGEND"||key=="XAXISLABEL"||key=="YAXISLABEL")TextValue(v,false);
                else if(key=="COLOR"||key=="GRIDCOLOR")EnumValue(v,"BLACK BLUE RED GREEN PURPLE MAROON YELLOW LIME OLIVE AQUA GRAY FUCHSIA NAVY TEAL SILVER ORANGE WHITE");
                else if(key=="XSCALE"||key=="YSCALE")EnumValue(v,"LOG LINEAR");
                else if(key=="AUTOSCALE"||key=="AUTOUPDATE"||key=="GRIDS"||key=="TICKS239"||key=="SHOWSCALE")EnumValue(v,"ON OFF");
                else if(key=="TOOLBAR")EnumValue(v,"VISIBLE HIDDEN");
                else if(key=="STYLE")EnumValue(v,"PLAIN BOLD ITALIC BOLDITALIC");
                else if(key=="OPAQUE")EnumValue(v,"YES NO");
                else if(key=="FORMAT"){if(!Regex.IsMatch(Join(v),@"^[AFE][0-9]{1,2}$",RegexOptions.IgnoreCase))Fail("invalid plot format.");}
                else Expression(v,false);
            }
        }
    }
}
