-- 332_nome_da_clinica_e_email.sql
-- O que é (DEC-569): o nome da clínica é só um nome. Não leva endereço de site nem e-mail e não usa o nome da RXSync; o
--   cadastro não aceita e-mail temporário; o convite da equipe e os avisos tratam o nome como texto comum.
-- Quem usa: o 20 (criar a conta), o 24 (o painel e a API), o 29 (Sobre a clínica e o convite da equipe), o 04 (a Central)
--   e o gatilho da tabela cadastro, que vale para qualquer outro caminho.
-- O que já existe não muda: só o nome que alguém escreve ou troca é conferido.
-- Pode rodar de novo: sim.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- O nome para conferir: minúsculo, sem acento nenhum (também os que o português não usa), com as letras parecidas de outros
-- alfabetos e as larguras especiais trazidas para a letra comum, e sem os caracteres invisíveis.
CREATE OR REPLACE FUNCTION rx_nome_plano(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(regexp_replace(translate(regexp_replace(lower(normalize(regexp_replace(translate(COALESCE(p, ''), U&'\3002\FF61', '..'),
      U&'[\00AD\034F\061C\180E\200B-\200F\202A-\202E\2060-\206F\FE00-\FE0F\FEFF]', '', 'g'), NFKD)), U&'[\0300-\036F]', '', 'g'),
    'аеорсхуѕікѵ' || 'ипոηɴ' || 'γυʏүұ' || 'ʀꜱᴄϲ', 'aeopcxysikv' || 'nnnnn' || 'yyyyy' || 'rscc'), '\s+', ' ', 'g'));
$$;
COMMENT ON FUNCTION rx_nome_plano(text) IS 'sql/332 (DEC-569): o nome sem acento, minúsculo e sem caractere invisível, só para conferir (nunca para mostrar).';

-- As terminações de endereço que existem (a lista oficial, parte ICANN da Public Suffix List, em 01/01/2027).
CREATE OR REPLACE FUNCTION rx_nome_terminacoes() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_split_to_array(btrim('
      aaa aarp abb abbott abbvie abc able abogado abudhabi ac academy accenture accountant accountants aco actor ad ads adult ae aeg aero aetna af afl africa ag agakhan agency
      ai aig airbus airforce airtel akdn al alibaba alipay allfinanz allstate ally alsace alstom am amazon americanexpress americanfamily amex amfam amica amsterdam analytics
      android anquan anz ao aol apartments app apple aq aquarelle ar arab aramco archi army arpa art arte as asda asia associates at athleta attorney au auction audi audible
      audio auspost author auto autos aw aws ax axa az azure ba baby baidu banamex band bank bar barcelona barclaycard barclays barefoot bargains baseball basketball bauhaus
      bayern bb bbc bbt bbva bcg bcn bd be beats beauty beer berlin best bestbuy bet bf bg bh bharti bi bible bid bike bing bingo bio biz bj black blackfriday blockbuster blog
      bloomberg blue bm bms bmw bn bnpparibas bo boats boehringer bofa bom bond boo book booking bosch bostik boston bot boutique box br bradesco bridgestone broadway broker
      brother brussels bs bt build builders business buy buzz bv bw by bz bzh ca cab cafe cal call calvinklein cam camera camp canon capetown capital capitalone car caravan
      cards care career careers cars casa case cash casino cat catering catholic cba cbn cbre cc cd center ceo cern cf cfa cfd cg ch chanel channel charity chase chat cheap
      chintai christmas chrome church ci cipriani circle cisco citadel citi citic city cl claims cleaning click clinic clinique clothing cloud club clubmed cm cn co coach codes
      coffee college cologne com commbank community company compare computer comsec condos construction consulting contact contractors cooking cool coop corsica country coupon
      coupons courses cpa cr credit creditcard creditunion cricket crown crs cruise cruises cu cuisinella cv cw cx cy cymru cyou cz dad dance data date dating datsun day dclk
      dds de deal dealer deals degree delivery dell deloitte delta democrat dental dentist desi design dev dhl diamonds diet digital direct directory discount discover dish diy
      dj dk dm dnp do docs doctor dog domains dot download drive dtv dubai dupont durban dvag dvr dz earth eat ec eco edeka edu education ee eg email emerck energy engineer
      engineering enterprises epson equipment ericsson erni es esq estate et eu eurovision eus events exchange expert exposed express extraspace fage fail fairwinds faith
      family fan fans farm farmers fashion fast fedex feedback ferrari ferrero fi fidelity fido film final finance financial fire firestone firmdale fish fishing fit fitness fj
      flickr flights flir florist flowers fly fm fo foo food football ford forex forsale forum foundation fox fr free fresenius frl frogans frontier ftr fujitsu fun fund
      furniture futbol fyi ga gal gallery gallo gallup game games gap garden gay gb gbiz gd gdn ge gea gent genting george gf gg ggee gh gi gift gifts gives giving gl glass gle
      global globo gm gmail gmbh gmo gmx gn godaddy gold goldpoint golf goodyear goog google gop got gov gp gq gr grainger graphics gratis green gripe grocery group gs gt gu
      gucci guge guide guitars guru gw gy hair hamburg hangout haus hbo hdfc hdfcbank health healthcare help helsinki here hermes hiphop hisamitsu hitachi hiv hk hkt hm hn
      hockey holdings holiday homedepot homegoods homes homesense honda horse hospital host hosting hot hotel hotels hotmail house how hr hsbc ht hu hughes hyatt hyundai ibm
      icbc ice icu id ie ieee ifm ikano il im imamat imdb immo immobilien in inc industries infiniti info ing ink institute insurance insure int international intuit
      investments io ipiranga iq ir irish is ismaili ist istanbul it itau itv jaguar java jcb je jeep jetzt jewelry jio jll jmp jnj jo jobs joburg jot joy jp jpmorgan jprs
      juegos juniper kaufen kddi ke kerryhotels kerryproperties kfh kg kh ki kia kids kim kindle kitchen kiwi km kn koeln komatsu kosher kp kpmg kpn kr krd kred kuokgroup kw ky
      kyoto kz la lacaixa lamborghini lamer land landrover lanxess lasalle lat latino latrobe law lawyer lb lc lds lease leclerc lefrak legal lego lexus lgbt li lidl life
      lifeinsurance lifestyle lighting like lilly limited limo lincoln link live living lk llc llp loan loans locker locus lol london lotte lotto love lpl lplfinancial lr ls lt
      ltd ltda lu lundbeck luxe luxury lv ly ma madrid maif maison makeup man management mango map market marketing markets marriott marshalls mattel mba mc mckinsey md me med
      media meet melbourne meme memorial men menu merck merckmsd mg mh miami microsoft mil mini mint mit mitsubishi mk ml mlb mls mma mn mo mobi mobile moda moe moi mom monash
      money monster mormon mortgage moscow moto motorcycles mov movie mp mq mr ms msd mt mtn mtr mu museum music mv mw mx my mz na nab nagoya name navy nba nc ne nec net
      netbank netflix network neustar new news next nextdirect nexus nf nfl ng ngo nhk ni nico nike nikon ninja nissan nissay nl no nokia norton now nowruz nowtv nr nra nrw ntt
      nu nyc nz obi observer office okinawa olayan olayangroup ollo om omega one ong onion onl online ooo open oracle orange org organic origins osaka otsuka ott ovh pa page
      panasonic paris pars partners parts party pay pccw pe pet pf pfizer ph pharmacy phd philips phone photo photography photos physio pics pictet pictures pid pin ping pink
      pioneer pizza pk pl place play playstation plumbing plus pm pn pnc pohl poker politie porn post pr praxi press prime pro prod productions prof progressive promo
      properties property protection pru prudential ps pt pub pw pwc py qa qpon quebec quest racing radio re read realestate realtor realty recipes red redumbrella rehab reise
      reisen reit reliance ren rent rentals repair report republican rest restaurant review reviews rexroth rich richardli ricoh ril rio rip ro rocks rodeo rogers room rs rsvp
      ru rugby ruhr run rw rwe ryukyu sa saarland safe safety sakura sale salon samsclub samsung sandvik sandvikcoromant sanofi sap sarl sas save saxo sb sbi sbs sc scb
      schaeffler schmidt scholarships school schule schwarz science scot sd se search seat secure security seek select sener services seven sew sex sexy sfr sg sh shangrila
      sharp shell shia shiksha shoes shop shopping shouji show si silk sina singles site sj sk ski skin sky skype sl sling sm smart smile sn sncf so soccer social softbank
      software sohu solar solutions song sony soy spa space sport spot sr srl ss st stada staples star statebank statefarm stc stcgroup stockholm storage store stream studio
      study style su sucks supplies supply support surf surgery suzuki sv swatch swiss sx sy sydney systems sz tab taipei talk taobao target tatamotors tatar tattoo tax taxi tc
      tci td tdk team tech technology tel temasek tennis teva tf tg th thd theater theatre tiaa tickets tienda tips tires tirol tj tjmaxx tjx tk tkmaxx tl tm tmall tn to today
      tokyo tools top toray toshiba total tours town toyota toys tr trade trading training travel travelers travelersinsurance trust trv tt tube tui tunes tushu tv tvs tw tz ua
      ubank ubs ug uk unicom university uno uol ups us uy uz va vacations vana vanguard vc ve vegas ventures verisign versicherung vet vg vi viajes video vig viking villas vin
      vip virgin visa vision viva vivo vlaanderen vn vodka volvo vote voting voto voyage vu wales walmart walter wang wanggou watch watches weather weatherchannel webcam weber
      website wed wedding weibo weir wf whoswho wien wiki williamhill win windows wine winners wme woodside work works world wow ws wtc wtf xbox xerox xihuan xin xxx xyz yachts
      yahoo yamaxun yandex ye yodobashi yoga yokohama you youtube yt yun zappos zara zero zip zm zone zuerich zw
  ', E' \n'), '\s+');
$$;
COMMENT ON FUNCTION rx_nome_terminacoes() IS 'sql/332 (DEC-569): as terminações de endereço de site que existem (com, br, online...), da lista oficial.';

-- Cada trecho "parte.parte" do nome, em ordem. É endereço quando uma parte é terminação de verdade e a de antes é o nome do site:
--   * com barra, dois-pontos, ? ou # logo depois ("x.co/abc"): sempre;
--   * depois de uma abreviação (dr., dra., ltda.): só nas terminações mais comuns ("Dr.Jo" e "Silva Ltda.ME" são nomes);
--   * depois de uma letra só: a terminação de 3 letras ou mais ("x.com"; "C.de" é abreviação);
--   * no resto, qualquer terminação. A de outro alfabeto (ou "xn--") conta como terminação.
CREATE OR REPLACE FUNCTION rx_nome_tem_endereco(p text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT n ~ '[a-z]:/' OR n ~ '//' OR n ~ '\mwww\.' OR n ~ '\S@\S' OR n ~ '\m\d{1,3}(\.\d{1,3}){3}\M'
      OR (strpos(n, '.') > 0 AND EXISTS (
        SELECT 1 FROM regexp_matches(n, '([[:alnum:]-]+(?:\.[[:alnum:]-]+)+)([/:?#]?)', 'g') m,
               LATERAL string_to_array(m[1], '.') x, LATERAL generate_series(2, cardinality(x)) i
         WHERE (x[i] = ANY (rx_nome_terminacoes()) OR x[i] LIKE 'xn--%' OR x[i] ~ '[^a-z0-9-]')
           AND CASE WHEN i = cardinality(x) AND m[2] <> '' THEN true
                    WHEN x[i - 1] = ANY (ARRAY['dr', 'dra', 'drs', 'dras', 'prof', 'profa', 'sr', 'sra', 'sta', 'sto', 'st', 'ltda', 'cia'])
                      THEN x[i] = ANY (ARRAY['com', 'net', 'org', 'info', 'app', 'dev', 'site', 'online', 'store', 'shop', 'link', 'click', 'page', 'web', 'xyz', 'top', 'club', 'live'])
                    WHEN length(x[i - 1]) = 1 THEN length(x[i]) > 2
                    ELSE true END))
    FROM (SELECT rx_nome_plano(p) AS n) z;
$$;
COMMENT ON FUNCTION rx_nome_tem_endereco(text) IS 'sql/332 (DEC-569): o nome traz um endereço de site ou um e-mail.';

CREATE OR REPLACE FUNCTION rx_nome_usa_rxsync(p text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(translate(rx_nome_plano(p), '5$', 'ss'), '[^a-z0-9]', '', 'g') LIKE '%rxsync%';
$$;
COMMENT ON FUNCTION rx_nome_usa_rxsync(text) IS 'sql/332 (DEC-569): o nome usa o nome da RXSync (também com espaço, ponto ou letra parecida no meio).';

-- A RXSync (CLI-000) e as clínicas de teste dela podem usar o nome da RXSync.
CREATE OR REPLACE FUNCTION rx_clinica_da_casa(c cadastro) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(c.cliente_id, '') = 'CLI-000' OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM';
$$;
COMMENT ON FUNCTION rx_clinica_da_casa(cadastro) IS 'sql/332 (DEC-569): a própria RXSync (CLI-000) ou uma clínica de teste dela (interna).';

-- O motivo, na frase que a pessoa lê; nulo = o nome pode.
CREATE OR REPLACE FUNCTION rx_nome_recusa(p text, p_da_casa boolean DEFAULT false) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN rx_nome_tem_endereco(p) THEN 'O nome não pode ter endereço de site nem e-mail. Se for uma abreviação, deixe um espaço depois do ponto.'
              WHEN NOT COALESCE(p_da_casa, false) AND rx_nome_usa_rxsync(p) THEN 'O nome não pode usar o nome da RXSync. Escreva o nome da sua clínica.' END;
$$;
COMMENT ON FUNCTION rx_nome_recusa(text, boolean) IS 'sql/332 (DEC-569): por que o nome não pode ser usado, na frase que a pessoa lê; nulo = pode. A RXSync e as clínicas de teste dela podem usar o nome da RXSync.';

-- O nome como texto comum, para e-mail e aviso: o endereço perde os pontos e as barras e nenhum programa o transforma em link.
CREATE OR REPLACE FUNCTION rx_nome_texto(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN rx_nome_tem_endereco(p)
    THEN btrim(regexp_replace(regexp_replace(regexp_replace(translate(normalize(COALESCE(p, ''), NFKC), U&'\3002\FF61', '..'), '[A-Za-z]+://', '', 'g'), '[/\\:@.]', ' ', 'g'), '\s+', ' ', 'g'))
    ELSE p END;
$$;
COMMENT ON FUNCTION rx_nome_texto(text) IS 'sql/332 (DEC-569): o nome como texto comum, para e-mail e aviso: um endereço perde os pontos e as barras e não vira link. O nome comum volta igual.';

-- rx_central_nome copiada do sql/027. Mudança: o nome sai como texto comum; o que usa o nome da RXSync dá lugar ao código da clínica.
CREATE OR REPLACE FUNCTION rx_central_nome(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_nome_usa_rxsync(n) AND NOT rx_clinica_da_casa(c) THEN c.cliente_id ELSE COALESCE(NULLIF(rx_nome_texto(n), ''), c.cliente_id) END
    FROM (SELECT COALESCE(NULLIF(btrim(c.nome_exibicao), ''), NULLIF(btrim(c._nome_fantasia), ''), NULLIF(btrim(c.razao_social), ''), c.cliente_id) AS n) x;
$$;

-- O e-mail temporário: o domínio, ou o de cima dele, está na lista dos mais usados. A lista não pega todos; domínio novo entra num SQL novo.
CREATE OR REPLACE FUNCTION rx_email_temporario(p text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT EXISTS (SELECT 1 FROM unnest(ARRAY['guerrillamail.com', 'guerrillamail.net', 'guerrillamail.org', 'guerrillamail.biz', 'guerrillamail.de', 'guerrillamail.info', 'guerrillamailblock.com', 'grr.la', 'sharklasers.com', 'pokemail.net', 'spam4.me',
      'mailinator.com', 'mailinator.net', 'mailinator2.com', 'yopmail.com', 'yopmail.net', 'yopmail.fr', 'cool.fr.nf', 'jetable.org', '10minutemail.com', '10minutemail.net', '10minutemail.org', '10minemail.com', '20minutemail.com', '20minutemail.it', '33mail.com',
      'temp-mail.org', 'temp-mail.io', 'temp-mail.com', 'tempmail.com', 'tempmail.net', 'tempmail.plus', 'tempmail.dev', 'tempmailo.com', 'tempmailaddress.com', 'tempail.com', 'tempr.email', 'tempinbox.com', 'temporary-mail.net', 'temporarymail.com', 'tmpmail.org', 'tmpmail.net', 'tmail.ws', 'mail-temp.com', 'mailtemp.net',
      'throwawaymail.com', 'throwaway.email', 'trashmail.com', 'trashmail.net', 'trashmail.de', 'trashmail.me', 'trash-mail.com', 'wegwerfmail.de', 'wegwerfmail.net', 'dispostable.com', 'disposablemail.com', 'discard.email', 'discardmail.com', 'discardmail.de',
      'getnada.com', 'nada.email', 'inboxkitten.com', 'inboxbear.com', 'maildrop.cc', 'mailnesia.com', 'mailcatch.com', 'mailnull.com', 'mailsac.com', 'mail.tm', 'mail.gw', 'mailpoof.com', 'moakt.com', 'moakt.cc', 'mohmal.com', 'mintemail.com', 'mytemp.email', 'mytrashmail.com',
      'fakeinbox.com', 'fakemail.net', 'fakemailgenerator.com', 'emailfake.com', 'email-fake.com', 'generator.email', 'emailondeck.com', 'emailtemporanea.com', 'emailtemporario.com.br', 'spambox.us', 'spamgourmet.com', 'spamex.com', 'burnermail.io', 'minutemail.com', 'luxusmail.org', 'dropmail.me', 'harakirimail.com', 'mailexpire.com', 'incognitomail.org', 'linshiyouxiang.net', 'crazymailing.com', 'tempmail.lol', 'smailpro.com', 'internxt.email']) t
    WHERE lower(split_part(btrim(COALESCE(p, '')), '@', 2)) = t OR lower(split_part(btrim(COALESCE(p, '')), '@', 2)) LIKE '%.' || t);
$$;
COMMENT ON FUNCTION rx_email_temporario(text) IS 'sql/332 (DEC-569): o e-mail é de um serviço de endereço temporário (a lista dos mais usados, e os subdomínios deles).';

-- A garantia no banco: qualquer caminho que escreva ou troque o nome passa por aqui. O valor igual ao que já estava nunca é conferido.
CREATE OR REPLACE FUNCTION rx_cadastro_nome_conferir() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v cadastro; v_casa boolean := rx_clinica_da_casa(NEW); m text;
BEGIN
  IF TG_OP = 'UPDATE' THEN v := OLD; ELSE SELECT * INTO v FROM cadastro WHERE cliente_id = NEW.cliente_id LIMIT 1; END IF;
  IF COALESCE(NEW.nome_exibicao, '') <> COALESCE(v.nome_exibicao, '') THEN m := rx_nome_recusa(NEW.nome_exibicao, v_casa); END IF;
  IF m IS NULL AND COALESCE(NEW._nome_fantasia, '') <> COALESCE(v._nome_fantasia, '') THEN m := rx_nome_recusa(NEW._nome_fantasia, v_casa); END IF;
  IF m IS NULL AND COALESCE(NEW.representante_nome, '') <> COALESCE(v.representante_nome, '') THEN m := rx_nome_recusa(NEW.representante_nome, v_casa); END IF;
  IF m IS NOT NULL THEN RAISE EXCEPTION '%', m USING ERRCODE = 'check_violation'; END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_cadastro_nome_conferir() IS 'sql/332 (DEC-569): gatilho do cadastro: o nome da clínica, o nome fantasia e o do representante que mudam passam pela rx_nome_recusa.';
DROP TRIGGER IF EXISTS cadastro_nome_conferir ON cadastro;
CREATE TRIGGER cadastro_nome_conferir BEFORE INSERT OR UPDATE OF nome_exibicao, _nome_fantasia, representante_nome ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_cadastro_nome_conferir();

-- rx_conta_pedir copiada do sql/149. Mudança: o nome e o e-mail são conferidos antes do resto.
CREATE OR REPLACE FUNCTION public.rx_conta_pedir(p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE r jsonb; k conta_codigos; q cadastro; v_msg text := rx_nome_recusa(p_dados->>'nome');
BEGIN
  IF v_msg IS NOT NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', v_msg));
  END IF;
  IF rx_email_temporario(p_dados->>'email') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'email', 'mensagem', 'Este e-mail é temporário. Use um que você acompanha: os códigos para entrar e os avisos vão para ele.'));
  END IF;
  r := rx_conta_pedir_ind(p_dados, p_ip, p_nav);
  IF COALESCE((r->'resposta'->>'ok')::boolean, false) AND COALESCE(r->>'codigo_id', '') ~ '^\d+$'
     AND COALESCE(p_dados->>'indicacao', '') <> '' THEN
    SELECT * INTO k FROM conta_codigos WHERE id = (r->>'codigo_id')::bigint AND fim = '';
    q := rx_indicacao_quem(p_dados->>'indicacao');
    IF k.id IS NOT NULL AND q.cliente_id IS NOT NULL AND q.cliente_id <> k.cliente_id THEN
      UPDATE cadastro SET indicacao_recebida = q.indicacao_codigo
       WHERE cliente_id = k.cliente_id AND indicacao_recebida = '';
    END IF;
  END IF;
  RETURN r;
END $function$;

-- rx_conta_minimo copiada do sql/180. Mudança: a conferência do nome.
CREATE OR REPLACE FUNCTION public.rx_conta_minimo(p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE v_aprov boolean;
  d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; c cadastro; v_cli text; v_linha jsonb; v_status text; v_nova boolean;
  v_nome text := left(btrim(regexp_replace(COALESCE(d->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_atende text := left(btrim(COALESCE(d->>'o_que_atende', '')), 3000);
  v_end text := left(btrim(COALESCE(d->>'endereco', '')), 300);
  v_htxt text := left(btrim(COALESCE(d->>'horario_texto', '')), 600);
  v_rt text := left(btrim(regexp_replace(COALESCE(d->>'resp_tecnico_nome', ''), '\s+', ' ', 'g')), 120);
  v_rtc text := left(btrim(regexp_replace(COALESCE(d->>'resp_tecnico_conselho', ''), '\s+', ' ', 'g')), 60);
  v_zap text := regexp_replace(COALESCE(d->>'whatsapp', ''), '\D', '', 'g');
  v_dias text[] := ARRAY['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sab'];
  v_nomes text[] := ARRAY['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];
  v_faixas jsonb := '[]'; f jsonb; i int; v_fim text; v_dia_txt text; v_txt text := ''; v_ab text; v_fe text; v_quando text;
BEGIN
  v_cli := rx_painel_sessao_cliente(p_sessao);
  IF v_cli IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  u := rx_painel_pessoa(p_sessao);
  IF u.id IS NULL OR u.papel <> 'dono' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
  END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = v_cli ORDER BY row_number LIMIT 1 FOR UPDATE;
  v_status := btrim(COALESCE(c.status, ''));
  v_nova := EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_cli AND contexto = 'cadastro_conta');
  IF btrim(COALESCE(c.data_golive, '')) <> '' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está no ar: estes dados mudam no painel, na tela da Assistente.'));
  END IF;
  -- O passo 'clinica' (a conta nova ou o cadastro antigo antes do onboarding) ou a conta nova já "Em implantação" (voltou
  -- ao D3 antes do go-live). Quem mandou o formulário do onboarding não passa por aqui: o que ele deu fica como está.
  IF NOT (rx_painel_primeiro(v_cli) = 'clinica' OR (v_status = 'Em implantação' AND v_nova)) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os dados da clínica desta conta mudam no painel, na tela da Assistente.'));
  END IF;
  IF length(v_nome) < 2 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', 'Escreva o nome da clínica.')); END IF;
  -- sql/332 (DEC-569): o nome que mudou não leva endereço nem o nome da RXSync.
  IF v_nome <> btrim(COALESCE(c.nome_exibicao, '')) AND rx_nome_recusa(v_nome, rx_clinica_da_casa(c)) IS NOT NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', rx_nome_recusa(v_nome, rx_clinica_da_casa(c))));
  END IF;
  IF length(v_atende) < 3 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'o_que_atende', 'mensagem', 'Conte o que a clínica atende (as especialidades ou os serviços).')); END IF;
  -- O WhatsApp da clínica: só o cadastro antigo sem o número manda (o painel pede pelo primeiro_numero).
  IF (rx_painel_primeiro_extra(v_cli)->>'primeiro_numero')::boolean THEN
    IF v_zap ~ '^55\d{10,11}$' THEN v_zap := substr(v_zap, 3); END IF;
    IF v_zap !~ '^\d{10,11}$' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'whatsapp', 'mensagem', 'Escreva o WhatsApp da clínica com o DDD.'));
    END IF;
  ELSE
    v_zap := '';
  END IF;
  -- Os horários: as faixas válidas de cada dia, sem sobreposição (a mesma regra do 22).
  IF jsonb_typeof(d->'horarios') = 'object' THEN
    FOR i IN 1..7 LOOP
      v_fim := ''; v_dia_txt := '';
      FOR f IN SELECT x FROM jsonb_array_elements(CASE jsonb_typeof(d->'horarios'->v_dias[i]) WHEN 'array' THEN d->'horarios'->v_dias[i]
                                                       WHEN 'object' THEN jsonb_build_array(d->'horarios'->v_dias[i]) ELSE '[]'::jsonb END) x
                ORDER BY x->>'abre' LOOP
        v_ab := btrim(COALESCE(f->>'abre', '')); v_fe := btrim(COALESCE(f->>'fecha', ''));
        CONTINUE WHEN v_ab !~ '^([01]\d|2[0-3]):[0-5]\d$' OR v_fe !~ '^([01]\d|2[0-3]):[0-5]\d$' OR v_fe <= v_ab OR (v_fim <> '' AND v_ab < v_fim);
        v_faixas := v_faixas || jsonb_build_object('dia', i - 1, 'abre', v_ab, 'fecha', v_fe);
        v_dia_txt := v_dia_txt || CASE WHEN v_dia_txt = '' THEN '' ELSE ' e ' END || v_ab || ' às ' || v_fe;
        v_fim := v_fe;
      END LOOP;
      IF v_dia_txt <> '' THEN v_txt := v_txt || CASE WHEN v_txt = '' THEN '' ELSE chr(10) END || v_nomes[i] || ': ' || v_dia_txt; END IF;
    END LOOP;
  END IF;
  IF jsonb_array_length(v_faixas) = 0 AND length(v_htxt) < 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'horarios', 'mensagem', 'Diga os horários de atendimento de pelo menos um dia.'));
  END IF;
  -- sql/180 (DEC-335): a aprovação do responsável técnico deixa de ser condição para começar. Se a clínica dá a declaração
  -- (com o nome e o registro no conselho), ela é registrada como antes (cláusula 9.2); sem ela, o cadastro segue.
  v_aprov := COALESCE(d->>'declaracao_rt', '') IN ('true', 'SIM') AND length(v_rt) >= 3 AND length(v_rtc) >= 3;
  -- A grade sempre recomeça do que veio agora (só o texto deixa a grade vazia, para não ficar a de antes).
  DELETE FROM grade_horarios WHERE cliente_id = v_cli;
  IF jsonb_array_length(v_faixas) > 0 THEN
    INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
    SELECT v_cli, (x->>'dia')::int, (x->>'abre')::time, (x->>'fecha')::time FROM jsonb_array_elements(v_faixas) x;
  END IF;
  -- A data no formato que o 22 grava (dd/mm/aaaa, hh:mm:ss, Brasília) e a versão do conteúdo aprovado.
  v_quando := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY, HH24:MI:SS');
  v_linha := jsonb_build_object('cliente_id', v_cli, 'nome_exibicao', v_nome, 'servicos', v_atende,
      'horario_funcionamento', COALESCE(NULLIF(v_htxt, ''), v_txt), 'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'))
    || CASE WHEN length(v_rt) >= 3 THEN jsonb_build_object('resp_tecnico_nome', v_rt) ELSE '{}' END
    || CASE WHEN length(v_rtc) >= 3 THEN jsonb_build_object('resp_tecnico_conselho', v_rtc) ELSE '{}' END
    || CASE WHEN v_aprov THEN jsonb_build_object('aprovacao_conteudo', 'SIM', 'data_aprovacao', v_quando,
      'aprovacao_registro', 'Declaração do responsável técnico no painel (Sobre a clínica): ' || v_rt || ' (' || v_rtc || '), em ' || v_quando
        || ', versão do conteúdo ' || left(md5(v_nome || chr(10) || v_atende || chr(10) || v_end || chr(10) || COALESCE(NULLIF(v_htxt, ''), v_txt)), 8) || '.') 
       -- sem a declaração agora, a aprovação de antes não fica marcada sobre o conteúdo novo (o registro fica como histórico)
       ELSE jsonb_build_object('aprovacao_conteudo', '', 'data_aprovacao', '') END
    || CASE WHEN v_end <> '' THEN jsonb_build_object('endereco_atendimento', v_end) ELSE '{}' END
    || CASE WHEN btrim(COALESCE(c._nome_fantasia, '')) = '' THEN jsonb_build_object('_nome_fantasia', v_nome) ELSE '{}' END
    || CASE WHEN v_zap <> '' THEN jsonb_build_object('numero_whatsapp', v_zap)
            -- A conta nova: o WhatsApp do criar a conta é o da clínica (Q-CP1-3). O cadastro antigo não usa o telefone,
            -- que era o celular pessoal de quem contratou.
            WHEN v_nova AND btrim(COALESCE(c.numero_whatsapp, '')) = '' AND regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g') <> ''
            THEN jsonb_build_object('numero_whatsapp', regexp_replace(c.telefone, '\D', '', 'g')) ELSE '{}' END;
  -- Na primeira vez, o que o 22 faz no fim do onboarding: a instância e o token da conexão (se ainda não tem), o onboarding
  -- concluído e "Em implantação" (o 23 faz o go-live quando o WhatsApp conectar).
  IF v_status <> 'Em implantação' THEN
    v_linha := v_linha || jsonb_build_object('token_onboarding', '', 'onboarding_status', 'Concluido', 'status', 'Em implantação')
      || CASE WHEN btrim(COALESCE(c.instancia_evolution, '')) = '' THEN jsonb_build_object('instancia_evolution', lower(regexp_replace(v_cli, '[^A-Za-z0-9]', '-', 'g'))) ELSE '{}' END
      || CASE WHEN btrim(COALESCE(c.token_conexao, '')) = '' THEN jsonb_build_object('token_conexao', rx_token_28()) ELSE '{}' END;
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', v_linha);
  PERFORM rx_painel_registrar('acao', jsonb_build_object('acao', 'conta_minimo', 'via', 'sessao', 'papel', 'dono', 'antigo', NOT v_nova), u.id, v_cli, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'proximo', 'conectar', 'faixas', jsonb_array_length(v_faixas)));
END $function$;

-- rx_central_validar copiada da versão em vigor (sql/320). Mudança: a conferência dos nomes.
CREATE OR REPLACE FUNCTION public.rx_central_validar(p_campo text, p_valor text, c cadastro, rec jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
AS $function$
DECLARE
  v text := btrim(COALESCE(p_valor, '')); atual text := btrim(COALESCE(to_jsonb(c) ->> p_campo, '')); lim int := rx_central_limite_campo(p_campo);
  dig text := regexp_replace(COALESCE(p_valor, ''), '\D', '', 'g'); itens text[]; x text; n int;
  ruim jsonb := jsonb_build_object('ok', false, 'mensagem', 'Valor inválido em "' || p_campo || '". Escolha uma das opções.');
  fora_plano text := ' Este recurso não está liberado para a clínica (' || CASE WHEN rx_teste_em_curso(c) THEN 'no teste, vale o Gestão' ELSE 'plano ' || lower(rx_central_plano(c)) END || '). Troque o plano ou libere o recurso.';
  ok_ boolean := true;
BEGIN
  -- Texto que já passava do limite e não foi mexido continua aceito (como no painel).
  IF lim IS NOT NULL AND length(v) > lim AND v <> atual THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '" tem ' || length(v) || ' letras; o limite é ' || lim || '.');
  END IF;
  -- sql/332 (DEC-569): o nome que mudou não leva endereço nem o nome da RXSync.
  IF p_campo IN ('nome_exibicao', '_nome_fantasia', 'representante_nome') AND v <> atual AND rx_nome_recusa(v, rx_clinica_da_casa(c)) IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', rx_nome_recusa(v, rx_clinica_da_casa(c)));
  END IF;
  CASE p_campo
  -- empresa (CPF, CNPJ e telefones só com dígitos)
  WHEN 'cnpj' THEN IF dig <> '' AND length(dig) <> 14 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CNPJ precisa de 14 dígitos.'); END IF; v := dig;
  WHEN 'representante_cpf' THEN IF dig <> '' AND length(dig) <> 11 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CPF precisa de 11 dígitos.'); END IF; v := dig;
  WHEN '_tipo_pessoa' THEN v := upper(v); IF v NOT IN ('', 'PJ', 'PF') THEN RETURN ruim; END IF;
  WHEN '_cep' THEN IF dig <> '' AND length(dig) <> 8 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CEP precisa de 8 dígitos.'); END IF; v := dig;
  WHEN '_uf' THEN v := upper(v); IF v <> '' AND v !~ '^[A-Z]{2}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'UF com 2 letras.'); END IF;
  WHEN 'email' THEN v := lower(v); IF v !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'E-mail inválido.'); END IF;
  WHEN 'telefone', 'numero_reserva', 'telefone_urgencia' THEN
    IF dig <> '' AND (length(dig) < 10 OR length(dig) > 13) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Telefone com DDD (10 a 13 dígitos).'); END IF; v := dig;
  WHEN 'whatsapp_alerta' THEN
    IF dig <> '' AND (length(dig) < 10 OR length(dig) > 13) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'WhatsApp com DDD (10 a 13 dígitos).'); END IF;
    IF dig <> '' AND right(dig, 8) = right(regexp_replace(COALESCE(c.numero_whatsapp, ''), '\D', '', 'g'), 8) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Esse é o mesmo número que a assistente atende: os avisos de urgência não chegariam a ninguém.');
    END IF; v := dig;
  -- assistente
  WHEN 'catalogo_de_vendas' THEN
    IF length(v) > (rec ->> 'info_extra')::int AND v <> atual THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'As informações extras têm ' || length(v) || ' letras; o limite da clínica é ' || (rec ->> 'info_extra') || '.');
    END IF;
  -- configurações
  WHEN 'numeros_sem_ia' THEN
    SELECT COALESCE(string_agg(t, ','), '') INTO v FROM (SELECT regexp_replace(s, '\D', '', 'g') t FROM regexp_split_to_table(COALESCE(p_valor, ''), '[,;/\n\r]+') s) z WHERE t <> '';   -- sql/320 (DEC-553)
    IF EXISTS (SELECT 1 FROM unnest(string_to_array(v, ',')) s WHERE s <> '' AND length(s) NOT BETWEEN 10 AND 13) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Confira os números: cada um com DDD, separados por vírgula.');
    END IF;
  WHEN 'fuso_horario' THEN IF v NOT IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha') THEN RETURN ruim; END IF;
  WHEN 'duracao_padrao_min', 'antecedencia_minima_h', 'janela_agendamento_dias', 'buffer_min' THEN
    IF v <> '' AND v !~ '^\d{1,4}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '": use só números (ou vazio).'); END IF;
  WHEN 'lembrete_horarios' THEN
    v := lower(v);
    IF v IN ('nao', 'não', '0') THEN v := 'nao';
    ELSIF v <> '' THEN
      SELECT array_agg(DISTINCT upper(btrim(s))) INTO itens FROM unnest(string_to_array(v, ',')) s WHERE btrim(s) <> '';
      IF array_length(itens, 1) > 5 THEN RETURN ruim; END IF;
      FOREACH x IN ARRAY itens LOOP
        IF NOT (x = 'M' OR (x ~ '^\d{1,2}$' AND x::int BETWEEN 1 AND 72)) THEN ok_ := false; END IF;
      END LOOP;
      IF NOT ok_ THEN RETURN ruim; END IF;
      SELECT string_agg(i, ',' ORDER BY (i = 'M'), CASE WHEN i = 'M' THEN 0 ELSE -i::int END) INTO v FROM unnest(itens) i;
    END IF;
  WHEN 'link_privacidade' THEN IF v <> '' AND v !~* '^https?://[^\s]+\.[^\s]+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 300);
  WHEN 'pausa_humano_horas' THEN IF v NOT IN ('', '5m', '10m', '15m', '30m', '45m', '1', '2', '4', '8', '12', '24', '48', 'nao') THEN RETURN ruim; END IF;
  WHEN 'followup_horas' THEN v := lower(v); IF v NOT IN ('', 'nao', '1', '2', '3', '4', '6', '12', '24') THEN RETURN ruim; END IF;
  WHEN 'pesquisa_horas' THEN IF v NOT IN ('', '1', '2', '6', '12', '24') THEN RETURN ruim; END IF;
  WHEN 'pesquisa_nota_minima' THEN IF v NOT IN ('', '8', '10') THEN RETURN ruim; END IF;
  WHEN 'link_agendamento' THEN IF v <> '' AND v !~* '^https://\S+\.\S+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 400);
  WHEN 'link_avaliacao_google' THEN IF v <> '' AND v !~* '^https://\S+\.\S+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 300);
  WHEN 'dono_whatsapp' THEN
    SELECT array_agg(DISTINCT t) INTO itens FROM (SELECT regexp_replace(s, '\D', '', 'g') t FROM regexp_split_to_table(COALESCE(p_valor, ''), '[,;/]') s) z WHERE t <> '';
    IF itens IS NOT NULL THEN
      IF array_length(itens, 1) > 3 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'No máximo 3 números.'); END IF;
      FOREACH x IN ARRAY itens LOOP
        IF length(x) < 10 OR length(x) > 13 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Cada número com DDD, separados por vírgula.'); END IF;
        IF right(x, 8) = right(regexp_replace(COALESCE(c.numero_whatsapp, ''), '\D', '', 'g'), 8) THEN
          RETURN jsonb_build_object('ok', false, 'mensagem', 'Um dos números é o próprio número que a assistente atende.');
        END IF;
      END LOOP;
    END IF;
    v := COALESCE(array_to_string(itens, ', '), '');
  WHEN 'briefing_horario' THEN IF v NOT IN ('', '6', '7', '8', '9', '10', '12', '18', '19', '20', '21') THEN RETURN ruim; END IF;
  WHEN 'briefing_dias' THEN IF v NOT IN ('', 'uteis', 'todos', 'com_consulta') THEN RETURN ruim; END IF;
  WHEN 'retorno_prazo_dias' THEN IF v <> '' AND NOT (v ~ '^\d{1,4}$' AND v::int BETWEEN 1 AND 3650) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Prazo de retorno: 1 a 3650 dias, ou vazio.'); END IF; v := CASE WHEN v = '' THEN '' ELSE v::int::text END;
  WHEN 'reativacao_dias' THEN IF v NOT IN ('', '90', '180', '365') THEN RETURN ruim; END IF;
  -- sql/176: a frequência do resumo do teste grátis (DEC-330); vazio = diário, o padrão
  WHEN 'resumo_teste_frequencia' THEN v := lower(v); IF v = '' THEN v := 'diario'; END IF; IF v NOT IN ('diario', 'semanal') THEN RETURN ruim; END IF;
  -- botões (recursos): 'SIM' ou vazio; os do Gestão só ligam se o recurso valer para a clínica (como no painel); o
  -- assistente de gestão e o "pode fazer alterações" pedem o assistente_painel, de todos os planos (sql/173)
  WHEN 'func_medicos', 'func_preconsulta', 'func_retorno', 'func_reativacao', 'pesquisa_ativa', 'assistente_dono_ativa', 'dono_pode_editar',
       'func_documentos', 'func_fila', 'func_reconhecer', 'func_tipo_visita', 'func_empilhamento' THEN
    v := upper(v); IF v NOT IN ('', 'SIM') THEN RETURN ruim; END IF;
    IF v = 'SIM' AND upper(atual) <> 'SIM' AND (rec ->> CASE p_campo
         WHEN 'func_medicos' THEN 'medicos' WHEN 'func_preconsulta' THEN 'preconsulta' WHEN 'func_retorno' THEN 'relacionamento'
         WHEN 'func_reativacao' THEN 'relacionamento' WHEN 'pesquisa_ativa' THEN 'pesquisa' WHEN 'assistente_dono_ativa' THEN 'assistente_painel'   -- sql/173
         WHEN 'dono_pode_editar' THEN 'assistente_painel' WHEN 'func_documentos' THEN 'documentos' WHEN 'func_fila' THEN 'fila'
         WHEN 'func_reconhecer' THEN 'reconhecer' WHEN 'func_tipo_visita' THEN 'tipo_visita' ELSE 'empilhamento' END)::boolean IS NOT TRUE THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '" não pode ligar.' || fora_plano);
    END IF;
  WHEN 'func_agendamento', 'func_briefing', 'func_lembretes', 'func_feriados', 'func_reservio', 'func_regras_linguagem', 'link_agendamento_ativo' THEN
    v := upper(v); IF v NOT IN ('', 'SIM') THEN RETURN ruim; END IF;
  -- limites (a franquia nunca abaixo de 5.000: Anexo I; limitar só nas condições da cláusula 11.4, conferidas fora daqui)
  WHEN 'franquia_mensagens' THEN
    IF v <> '' AND NOT (dig = v AND v ~ '^\d{1,7}$') THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Franquia: só números (ou vazio = 5.000).'); END IF;
    IF v <> '' AND v::int < 5000 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A franquia não pode ficar abaixo de 5.000 mensagens (Anexo I dos Termos).'); END IF;
  WHEN 'limitar_franquia' THEN v := upper(v); IF v NOT IN ('', 'SIM', 'NAO') THEN RETURN ruim; END IF;
  WHEN 'dono_limite_dia' THEN IF v <> '' AND v !~ '^\d{1,4}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Perguntas por dia ao assistente de gestão: só números (ou vazio = pelo plano: 20 no Essencial e no teste, 60 nos outros).'); END IF;
  WHEN 'relac_limite_dia' THEN IF v <> '' AND NOT (v ~ '^\d{1,3}$' AND v::int BETWEEN 10 AND 100) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Avisos por dia: 10 a 100, ou vazio (30).'); END IF;
  WHEN 'limite_info_extra' THEN IF v <> '' AND NOT (v ~ '^\d{3,5}$' AND v::int BETWEEN 100 AND 20000) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Informações extras: 100 a 20.000 letras, ou vazio (pelo plano).'); END IF;
  WHEN 'envio_limite_dia' THEN
    IF v <> '' AND NOT (v ~ '^\d{1,4}$' AND v::int BETWEEN 1 AND 1000) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Envios por dia: 1 a 1000, ou vazio (regra padrão).'); END IF;
    IF v <> '' AND NOT (rec ->> 'enterprise')::boolean THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Envio de mensagens pela API é só do Enterprise.'); END IF;
  ELSE NULL;  -- texto livre: só tira os espaços das pontas
  END CASE;
  RETURN jsonb_build_object('ok', true, 'valor', v);
END $function$;

-- rx_painel_equipe_convidar copiada do sql/100. Mudança: o e-mail da própria RXSync não é convidado; o assunto do convite não leva mais o nome; no texto, ele já vem da rx_painel_nome, como texto comum.
CREATE OR REPLACE FUNCTION public.rx_painel_equipe_convidar(p_dono painel_usuarios, p_email text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE v_email text := lower(btrim(COALESCE(p_email, ''))); x painel_usuarios; n int; v_nome text := rx_painel_nome(p_dono.cliente_id);
BEGIN
  IF v_email !~ '^[^[:space:]@#]+@[^[:space:]@#]+\.[^[:space:]@#]+$' OR length(v_email) > 160 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite um e-mail válido.'));
  END IF;
  -- sql/332 (DEC-569): o endereço da própria RXSync só entra na equipe das clínicas dela.
  IF v_email ~ '@([^@]+\.)?rxsync\.com\.br$' AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = p_dono.cliente_id AND rx_clinica_da_casa(c)) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail é da RXSync. Convide o e-mail de alguém da sua equipe.'));
  END IF;
  SELECT * INTO x FROM painel_usuarios WHERE email = v_email;
  IF x.id IS NOT NULL AND x.cliente_id <> p_dono.cliente_id THEN
    -- Convite vencido em outra clínica não prende o e-mail: a linha antiga é guardada com outro nome (o registro fica).
    IF x.papel = 'equipe' AND (x.desativado_em IS NOT NULL OR rx_painel_equipe_situacao(x) = 'convite_vencido') THEN
      UPDATE painel_usuarios SET email = email || '#saiu-' || id, desativado_em = COALESCE(desativado_em, now()) WHERE id = x.id;
      x := NULL;
    ELSE
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail já entra no painel de outra clínica. Use outro e-mail.'));
    END IF;
  END IF;
  IF EXISTS (SELECT 1 FROM cadastro c WHERE lower(btrim(c.email)) = v_email AND btrim(COALESCE(c.status, '')) <> 'Dados apagados') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      CASE WHEN EXISTS (SELECT 1 FROM cadastro c WHERE lower(btrim(c.email)) = v_email AND c.cliente_id = p_dono.cliente_id)
           THEN 'Este é o e-mail do cadastro da clínica (o do dono). Convide o e-mail da pessoa.'
           ELSE 'Este e-mail está no cadastro de outra clínica. Use outro e-mail.' END));
  END IF;
  IF x.id IS NOT NULL AND (x.papel = 'dono' OR (x.desativado_em IS NULL AND x.senha_hash IS NOT NULL)) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta pessoa já entra no painel.'));
  END IF;
  SELECT count(*) INTO n FROM painel_usuarios u WHERE u.cliente_id = p_dono.cliente_id AND u.papel = 'equipe' AND u.desativado_em IS NULL
     AND u.id IS DISTINCT FROM x.id AND rx_painel_equipe_situacao(u) <> 'convite_vencido';
  IF n >= 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A equipe já tem 3 pessoas. Remova alguém antes de convidar outra.'));
  END IF;
  SELECT count(*) INTO n FROM painel_registro WHERE cliente_id = p_dono.cliente_id AND evento = 'equipe_convite' AND quando > now() - interval '1 day';
  IF n >= 10 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram 10 convites hoje. Tente amanhã.'));
  END IF;
  IF x.id IS NOT NULL THEN
    -- Convite de novo para quem já esteve na lista desta clínica (removida ou com convite vencido): começa do zero.
    UPDATE painel_usuarios SET papel = 'equipe', senha_hash = NULL, senha_em = NULL, desativado_em = NULL, criado_em = now(), convidado_por = p_dono.id
     WHERE id = x.id RETURNING * INTO x;
    UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = x.id AND usado_em IS NULL;
  ELSE
    INSERT INTO painel_usuarios (cliente_id, email, papel, convidado_por) VALUES (p_dono.cliente_id, v_email, 'equipe', p_dono.id) RETURNING * INTO x;
  END IF;
  PERFORM rx_painel_registrar('equipe_convite', jsonb_build_object('pessoa', x.id), p_dono.id, p_dono.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Convite enviado para ' || v_email || '. Ele vale 7 dias.'),
    'email_aviso', rx_painel_email(v_email, 'Convite para o painel da RXSync',
      '<p style="font-size:18px;color:#0f172a"><strong>Este e-mail entrou na equipe de ' || rx_html(v_nome) || ' no painel da RXSync.</strong></p>'
      || '<p>Para entrar, abra <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>, toque em "Criar senha" e use este e-mail. '
      || 'Um código de 6 dígitos chega aqui para confirmar. O convite vale 7 dias.</p>'
      || '<p>Na equipe, você cuida da agenda, dos pacientes e das configurações da assistente. Plano e pagamento, equipe, exclusão da conta e os dados de contato ficam só com o dono.</p>'
      || '<p>Se você não esperava este convite, ignore este e-mail.</p>'));
END $function$;
