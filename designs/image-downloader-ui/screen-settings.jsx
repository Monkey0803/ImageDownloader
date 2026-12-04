/* ============================================================
   screen-settings.jsx — 设置
   ============================================================ */

function SettingsScreen(props) {
  const {
    concurrency, onConcurrency, notice, category, onOpen, onBack,
    pictureQuality, onPictureQuality, downloadLocation, onDownloadLocation, wifiOnly, onWifiOnly,
    theme, themeMode, onThemeMode, themeOptions,
    lightEffect, onLightEffect,
    matType, onMatType, matLevelMode, onMatLevelMode, deviceLevel, resolvedLevel,
    grip, onGrip, hand,
    antiPeek, onAntiPeek,
    onCleanTemp, onClearAll,
  } = props;

  const themeName = theme === 'dark' ? '深色' : '浅色';
  const LEVEL_NAME = { exquisite: '精致', gentle: '均衡', smooth: '轻盈' };
  const TIER_NAME = { exquisite: '高算力', gentle: '中算力', smooth: '低算力' };
  const immersiveDegraded = matType === 'immersive' && resolvedLevel === 'smooth';
  const [autoplay, setAutoplay] = useState(true);
  const [hdr, setHdr] = useState(true);
  const [appLock, setAppLock] = useState(false);
  const [autoLock, setAutoLock] = useState('立即');
  const [editQuality, setEditQuality] = useState('高质量 JPEG');
  const [advancedOpen, setAdvancedOpen] = useState(false);
  const qualityNames = { original: '原图优先', display: '网页显示图', all: '全部候选' };
  const locationNames = { app: '应用文件', gallery: '系统相册', custom: '自定义目录' };
  const titles = { download: '下载与保存', appearance: '外观与显示', system: '系统特性',
    security: '安全', edit: '编辑', data: '数据' };
  const entry = (id, icon, aux) => <ListRow icon={icon} title={titles[id]} aux={aux}
    onClick={() => onOpen(id)} right={<Icon name="chevronRight" size={16} />} />;

  return (
    <div className="screen fade-swap" data-screen-label="设置" data-titlebar="normal">
      <Titlebar title={titles[category] || '设置'} onBack={category ? onBack : undefined} />

      <div className="scroll scroll--plain">
        {!category ? <div>
          <Card className="card--flush">
            {entry('download', 'download', qualityNames[pictureQuality] + ' · ' + locationNames[downloadLocation])}
            {entry('appearance', 'sparkle', (themeMode === 'system' ? '跟随系统' : themeName)
              + ' · 动图' + (autoplay ? '自动播放' : '静止'))}
            {entry('system', 'grip', '智感握姿' + (grip ? '已开启' : '已关闭')
              + ' · 防窥' + (antiPeek ? '已开启' : '已关闭'))}
            {entry('security', 'shield', '应用锁' + (appLock ? '已开启 · ' + autoLock : '已关闭'))}
            {entry('edit', 'brush', editQuality)}
            {entry('data', 'archive', '应用文件与记录')}
          </Card>
          <p className="tiny" style={{ textAlign: 'center', paddingTop: 'var(--sp-2)' }} lang="zh">
            图片下载管理 · 1.0.0
          </p>
        </div> : null}
        {category === 'download' ?
        <div>
          <Card className="card--flush">
            <ListRow icon="image" title="取图方式"
              aux="扫描网页时选择图片地址，不会重新编码已下载文件"
              right={<select className="setting-select" value={pictureQuality} onChange={(event) => onPictureQuality(event.target.value)}>
                <option value="original">原图优先</option>
                <option value="display">网页显示图</option>
                <option value="all">全部候选</option>
              </select>} />
            <ListRow icon="archive" title="默认保存位置"
              aux="下载前可为本次任务单独选择位置；应用内始终保留原件"
              right={<select className="setting-select" value={downloadLocation} onChange={(event) => onDownloadLocation(event.target.value)}>
                <option value="app">应用文件</option>
                <option value="gallery">系统相册</option>
                <option value="custom">自定义目录</option>
              </select>} />
            <ListRow icon="wifi" title="仅 Wi-Fi 下载" aux="只影响之后启动的任务"
              right={<Switch on={wifiOnly} onToggle={() => onWifiOnly(!wifiOnly)} label="仅 Wi-Fi 下载" />} />
            <ListRow icon="download" title="同时下载数量" aux="超出的任务自动排队，范围 1–10"
              right={<select className="setting-select" value={concurrency} onChange={(event) => onConcurrency(Number(event.target.value))}>
                {Array.from({ length: 10 }, (_, index) => <option key={index + 1} value={index + 1}>{index + 1}</option>)}
              </select>} />
          </Card>
        </div> : null}
        {category === 'appearance' ? <div>
          <SectionHead title="外观" />
          <Card className="card--flush">
            <div className="list__row list__row--icon" style={{ alignItems: 'flex-start' }}>
              <span className="list__icon"><Icon name={theme === 'dark' ? 'moon' : 'sun'} size={20} /></span>
              <div className="list__text">
                <span className="list__title" lang="zh">主题</span>
                <span className="list__aux" lang="zh">
                  {themeMode === 'system' ? '跟随系统 · 当前为' + themeName : '固定为' + themeName}
                </span>
                <div style={{ marginTop: 'var(--sp-5)' }}>
                  <Segmented value={themeMode} onChange={onThemeMode} options={themeOptions} />
                </div>
              </div>
            </div>
          </Card>
        </div> : null}

        {category === 'appearance' ? <div>
          <SectionHead title="显示效果" meta="HarmonyOS">
            <button type="button" className="setting-advanced-action"
              onClick={() => setAdvancedOpen(!advancedOpen)}>
              {advancedOpen ? '收起高级设置' : '高级设置'}
            </button>
          </SectionHead>

          <Card className="card--flush">
            <ListRow
              icon="sparkle"
              iconTone="brand"
              title="沉浸光感"
              aux="触摸时材质表面被点亮，并带交互形变"
              right={<Switch on={lightEffect} onToggle={() => onLightEffect(!lightEffect)} label="沉浸光感" />}
            />

            <ListRow icon="image" title="图片动图自动播放" aux="图库与任务中的动图、实况照片"
              right={<Switch on={autoplay} onToggle={() => setAutoplay(!autoplay)} label="图片动图自动播放" />} />
          </Card>

          {advancedOpen ? <Card className="card--flush" style={{ marginTop: 'var(--sp-6)' }}>
            <ListRow icon="image" title="HDR 显示" aux="关闭后以 SDR 显示"
              right={<Switch on={hdr} onToggle={() => setHdr(!hdr)} label="HDR 显示" />} />
            <div className="list__row list__row--icon" style={{ alignItems: 'flex-start' }}>
              <span className="list__icon"><Icon name="layers" size={20} /></span>
              <div className="list__text">
                <span className="list__title" lang="zh">材质类型</span>
                <span className="list__aux" lang="zh">
                  {matType === 'immersive'
                    ? immersiveDegraded
                      ? '设备不支持时降级为静态模糊（当前已降级）'
                      : '沉浸式材质 · 含边缘流光'
                    : '由系统按场景自动选择材质风格'}
                </span>
                <div style={{ marginTop: 'var(--sp-5)' }}>
                  <Segmented
                    value={matType}
                    onChange={onMatType}
                    options={[
                      { value: 'adaptive', label: '自适应' },
                      { value: 'immersive', label: '沉浸式' },
                    ]}
                  />
                </div>
              </div>
            </div>

            <div className="list__row list__row--icon" style={{ alignItems: 'flex-start' }}>
              <span className="list__icon"><Icon name="sliders" size={20} /></span>
              <div className="list__text">
                <span className="list__title" lang="zh">材质等级</span>
                <span className="list__aux" lang="zh">
                  {matLevelMode === 'auto'
                    ? '跟随设备 · 本机为' + LEVEL_NAME[deviceLevel] + '（' + TIER_NAME[deviceLevel] + '）'
                    : '已手动设为' + LEVEL_NAME[resolvedLevel] + '，模糊与透明度随之变化'}
                </span>
                <div style={{ marginTop: 'var(--sp-5)' }}>
                  <Segmented
                    value={matLevelMode}
                    onChange={onMatLevelMode}
                    options={[
                      { value: 'auto', label: '跟随设备' },
                      { value: 'exquisite', label: '精致' },
                      { value: 'gentle', label: '均衡' },
                      { value: 'smooth', label: '轻盈' },
                    ]}
                  />
                </div>
              </div>
            </div>
          </Card> : null}
        </div> : null}

        {category === 'system' ? <div>
          <Card className="card--flush">
            <ListRow
              icon="grip"
              title="智感握姿"
              aux={grip
                ? '主操作跟随握持手 · 当前握持' + (hand === 'left' ? '左手' : '右手')
                : '按握持手调整主操作位置'}
              right={<Switch on={grip} onToggle={() => onGrip(!grip)} label="智感握姿" />}
            />
            <ListRow
              icon="shield"
              title="防窥保护"
              aux={antiPeek
                ? '已接入 · 检测到窥视时立即隐藏内容'
                : '检测到他人窥视时隐藏内容并顶部提醒'}
              right={<Switch on={antiPeek} onToggle={() => onAntiPeek(!antiPeek)} label="防窥保护" />}
            />
          </Card>

          <p className="setting-foot" lang="zh">
            智感握姿与防窥保护由设备能力提供；可先在系统设置中开启，再返回应用查看生效状态。
          </p>
        </div> : null}

        {category === 'security' ? <div>
          <Card className="card--flush">
            <ListRow icon="shield" title="应用锁" aux="打开应用时验证身份"
              right={<Switch on={appLock} onToggle={() => setAppLock(!appLock)} label="应用锁" />} />
            <ListRow icon="clock" title="自动锁定" aux="返回应用时决定是否重新认证"
              right={appLock ? <select className="setting-select" value={autoLock}
                onChange={(event) => setAutoLock(event.target.value)}>
                {['立即', '1 分钟', '5 分钟', '15 分钟'].map((value) => <option key={value}>{value}</option>)}
              </select> : <span>{autoLock}</span>} />
          </Card>
        </div> : null}

        {category === 'edit' ? <div>
          <Card className="card--flush">
            <ListRow icon="brush" title="编辑副本科质" aux="保存编辑副本时使用的画质"
              right={<select className="setting-select" value={editQuality}
                onChange={(event) => setEditQuality(event.target.value)}>
                {['高质量 JPEG', '体积优先 JPEG', '无损 PNG'].map((value) => <option key={value}>{value}</option>)}
              </select>} />
          </Card>
        </div> : null}

        {category === 'data' ? <div>
          <Card className="card--flush">
            <ListRow
              icon="trash"
              title="清理临时文件"
              aux="打包中断后残留在暂存目录的图片"
              onClick={onCleanTemp}
              right={<Icon name="chevronRight" size={15} />}
            />
            <ListRow
              icon="xCircle"
              title="清空全部下载记录"
              aux="删除应用内的文件与记录，已导出的副本不受影响"
              onClick={onClearAll}
              right={<Icon name="chevronRight" size={15} />}
            />
          </Card>
        </div> : null}
      </div>

      <Toast text={notice} />
    </div>
  );
}

Object.assign(window, { SettingsScreen });
