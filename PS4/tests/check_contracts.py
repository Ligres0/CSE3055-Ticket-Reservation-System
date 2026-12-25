import re, pathlib, sys
root=pathlib.Path(__file__).resolve().parents[2]
if len(sys.argv) != 2:
    raise SystemExit('Usage: python PS4/tests/check_contracts.py <output.sql>')
src=root/'PS4/src'
sql=(root/'PS3/sql/06_procedures.sql').read_text()
procs={}
for m in re.finditer(r'CREATE OR ALTER PROCEDURE dbo\.(\w+)\s*(.*?)\nAS\b',sql,re.S):
    procs[m[1]]={p[0]:(p[1].upper(),p[2] or '') for p in re.findall(r'(@\w+)\s+(\w+(?:\([\d,]+\)|\(MAX\))?)(\s*=\s*[^,\n]+)?',m[2],re.I)}
def q(s):return "N'"+s.replace("'","''")+"'"
def args_for(chunk):
    types={}
    for name,typ,size in re.findall(r'Db\.(Int|Text|Money|Decimal|Date|Output)\("(@\w+)"(?:,\s*(-?\d+))?',chunk):
        if name=='Text': t='nvarchar('+('max' if size=='-1' else size)+')'
        else:t={'Int':'int','Output':'int','Money':'decimal(12,2)','Date':'datetime2(0)','Decimal':'decimal(19,4)'}[name]
        types[typ]=t
    return types
queries=[]; calls=[]
for f in sorted(src.rglob('*.cs')):
    txt=f.read_text()
    for m in re.finditer(r'QueryAsync\(\s*(""".*?"""|"(?:[^"\\]|\\.)*")',txt,re.S):
        literal=m[1]; query=literal[3:-3] if literal.startswith('"""') else literal[1:-1]
        chunk=txt[m.end():]; chunk=chunk[:chunk.index(';')]
        cols=re.findall(r'\br.Get<(\w+\??)>\("(\w+)"\)',chunk)
        types=args_for(chunk)
        vars=set(re.findall(r'@\w+',query))
        if vars-types.keys():raise Exception((f,vars-types.keys(),query))
        decl=', '.join(n+' '+types[n] for n in sorted(vars))
        queries.append((str(f.relative_to(src)),query.strip(),decl,cols))
    for m in re.finditer(r'ExecuteAsync\("dbo\.(\w+)"',txt):
        proc=m[1]; chunk=txt[m.end():];chunk=chunk[:chunk.index(';')]
        types=args_for(chunk)
        # output arguments may be declared in method earlier; find named locals and exact parameters.
        called=set(re.findall(r'"(@\w+)"',chunk))
        for local,p in re.findall(r'var\s+(\w+)\s*=\s*(?:Db.Output|new SqlParameter)\("(@\w+)"',txt[:m.start()]):
            if re.search(r'\b'+local+r'\b',chunk):called.add(p)
        expected=procs[proc]; required={k for k,v in expected.items() if not v[1]}
        if required-called or called-expected.keys():raise Exception((f,proc,required-called,called-expected.keys()))
        calls.append((str(f.relative_to(src)),proc))
# Validate output metadata using actual SQL Server instance.
out=['SET NOCOUNT ON;',"IF DB_NAME()<>N'Stage6_150123003' THROW 51800, 'Use isolated database only.', 1;",'DECLARE @Meta TABLE (name sysname, system_type_name nvarchar(256), error_number int);']
maptypes={'int':'int','long':'bigint','decimal':'decimal','string':'nvarchar','DateTime':'datetime2','bool':'bit'}
for i,(path,query,decl,cols) in enumerate(queries,1):
    label=f'{i:02} {path}'
    out += ['DELETE FROM @Meta;',f'INSERT INTO @Meta SELECT name, system_type_name, error_number FROM sys.dm_exec_describe_first_result_set({q(query)}, {q(decl) if decl else "NULL"}, 0);',
      f'IF EXISTS(SELECT 1 FROM @Meta WHERE error_number IS NOT NULL) OR NOT EXISTS(SELECT 1 FROM @Meta WHERE name IS NOT NULL) THROW 51901, {q(label+" metadata error")}, 1;']
    for typ,col in sorted(set(cols)):
        t=maptypes[typ.rstrip('?')]
        accepted={'nvarchar':['nvarchar','varchar','nchar','char','sysname','text','ntext'], 'decimal':['decimal','numeric','money','smallmoney'], 'datetime2':['datetime2','date','datetime','smalldatetime']}.get(t,[t])
        cond=' OR '.join(f'system_type_name={q(a)} OR system_type_name LIKE {q(a+"(%")}' for a in accepted)
        out += [f'IF NOT EXISTS(SELECT 1 FROM @Meta WHERE name={q(col)} AND ({cond})) BEGIN SELECT * FROM @Meta; THROW 51902, {q(label+" column "+col+" expected "+t)}, 1; END;']
    out.append('PRINT '+q('PASS: '+label)+';')
out.append(f"PRINT 'PASS: {len(queries)} read contracts';")
pathlib.Path(sys.argv[1]).write_text('\n'.join(out)+'\n')
print('Procedure calls validated:', len(calls), 'unique procedures:',len(set(c[1] for c in calls)))
print('Read contracts:',len(queries))
