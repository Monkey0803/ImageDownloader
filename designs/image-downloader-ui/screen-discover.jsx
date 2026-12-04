/* ============================================================
   screen-discover.jsx — 发现
   address pill → in-app browser → scan sweep → image grid → dock
   ============================================================ */

const PINS = [
  { left: '22%', top: '26%' },
  { left: '68%', top: '18%' },
  { left: '46%', top: '62%' },
  { left: '82%', top: '72%' },
];

function MiniBrowser(props) {
  const { page, heroThumb, count, sweeping, onRescan } = props;
  return (
    <div className="browser">
      <div className="browser__chrome">
        <span className="browser__dots">
          <i /><i /><i />
        </span>
        <span className="browser__url" lang="en">
          <Icon name="globe" size={12} stroke={2} />
          <span className="browser__urltext">{page.url}</span>
        </span>
        <button
          type="button"
          className="browser__rescan"
          aria-label="重新扫描"
          onClick={onRescan}
        >
          <Icon name="refresh" size={16} />
        </button>
      </div>

      <div className="browser__viewport">
        <Img src={heroThumb} alt={page.title} fallback="WEB" />
        <span className="browser__tint" />
        {sweeping ? <span className="browser__sweep" /> : null}
        {!sweeping && PINS.map((pin, index) =>
          <span
            key={index}
            className="browser__pin"
            style={{ left: pin.left, top: pin.top, animationDelay: (index * 70) + 'ms' }}
          >
            {index + 1}
          </span>
        )}
      </div>

      <div className="browser__foot">
        <span className="browser__title" lang="zh">{page.title}</span>
        <span className="browser__meta tnum">
          <Icon name="image" size={13} stroke={2} />
          {count} 张
        </span>
      </div>
    </div>
  );
}

function DiscoverScreen(props) {
  const {
    address, onAddressChange, onOpen, onPaste, resultsOpen, onShowResults, onBack,
    images, selectedIds, onToggle, onSelectAll, onInvert, onClearAll,
    mode, onModeChange, onDownload,
    scanning, onRescan, notice, completionNotice, onNoticeAction, onNoticeDismiss,
    pictureQuality, onPictureQuality, scannedQuality, downloadLocation,
    grip, hand, onFlipHand,
  } = props;

  const selectedCount = selectedIds.length;
  const [selectionOnly, setSelectionOnly] = useState(false);
  const [filterText, setFilterText] = useState('');
  const [quickFilter, setQuickFilter] = useState('all');
  const [filtersOpen, setFiltersOpen] = useState(false);
  const [sortOrder, setSortOrder] = useState('page');
  const [onlyNew, setOnlyNew] = useState(false);
  const [filterFormat, setFilterFormat] = useState('');
  const [minWidth, setMinWidth] = useState('');
  const [minHeight, setMinHeight] = useState('');
  const [filterUrl, setFilterUrl] = useState('');
  const [nameMode, setNameMode] = useState('original');
  const [reviewOpen, setReviewOpen] = useState(false);
  const [reviewLocation, setReviewLocation] = useState(downloadLocation);
  const visibleImages = images.filter((image) => {
    if (selectionOnly && !selectedIds.includes(image.id)) return false;
    if (onlyNew && image.downloaded) return false;
    if (filterFormat === 'other' && ['jpg', 'jpeg', 'png', 'gif', 'webp'].includes(image.kind)) return false;
    if (filterFormat && filterFormat !== 'other' && image.kind !== filterFormat) return false;
    if (minWidth && image.width < Number(minWidth)) return false;
    if (minHeight && image.height < Number(minHeight)) return false;
    if (filterUrl.trim() && !image.url.toLowerCase().includes(filterUrl.trim().toLowerCase())) return false;
    if (filterText.trim() && !(image.name + ' ' + image.description + ' ' + image.url)
      .toLowerCase().includes(filterText.trim().toLowerCase())) return false;
    if (quickFilter === 'large' && (Math.max(image.width, image.height) < 1200
      || Math.min(image.width, image.height) < 800)) return false;
    if (quickFilter === 'landscape' && image.width <= image.height) return false;
    if (quickFilter === 'portrait' && image.height <= image.width) return false;
    return true;
  }).sort((left, right) => sortOrder === 'name' ? left.name.localeCompare(right.name)
    : sortOrder === 'size' ? right.width * right.height - left.width * left.height : left.page - right.page);
  const hasFilters = selectionOnly || filterText.trim() || quickFilter !== 'all' || sortOrder !== 'page'
    || onlyNew || filterFormat || minWidth || minHeight || filterUrl.trim();
  const clearFilters = () => {
    setSelectionOnly(false); setFilterText(''); setQuickFilter('all'); setSortOrder('page');
    setOnlyNew(false); setFilterFormat(''); setMinWidth(''); setMinHeight(''); setFilterUrl('');
  };
  const revealFilterInput = (event) => {
    const input = event.currentTarget;
    window.setTimeout(() => {
      if (input.isConnected) input.scrollIntoView({ block: 'nearest' });
    }, 300);
  };
  const visibleIds = visibleImages.map((image) => image.id);
  const hiddenSelectedCount = selectedIds.filter((id) => !visibleIds.includes(id)).length;
  const selectedBytes = images
    .filter((image) => selectedIds.indexOf(image.id) >= 0)
    .reduce((sum, image) => sum + image.size, 0);

  return (
    <div className="screen fade-swap" data-screen-label={resultsOpen ? '查看图片' : '发现'}
      data-titlebar={resultsOpen ? 'normal' : 'secondary'}>
      <Titlebar
        title={resultsOpen ? '' : '发现'}
        subtitle={!resultsOpen && scanning ? '正在扫描当前网页…' : undefined}
        onBack={resultsOpen ? () => { setFiltersOpen(false); onBack(); } : undefined}
        content={resultsOpen ? <SearchPill value={filterText} placeholder="搜索图片"
          onChange={setFilterText} /> : undefined}
        actions={resultsOpen ? [{ label: '更多筛选', icon: 'sliders', active: !!hasFilters || filtersOpen,
          onClick: () => setFiltersOpen(true) }] : []}
      />

      <div className="scroll">
        {!resultsOpen ? <React.Fragment>
        <SearchPill
          value={address}
          placeholder="输入网页或图片链接"
          onChange={onAddressChange}
          onSubmit={onOpen}
          onPaste={onPaste}
          actionLabel="打开"
          actionIcon="arrowRight"
          icon="globe"
        />

        <MiniBrowser
          page={KD.PAGE}
          heroThumb={images.length ? images[0].thumb : ''}
          count={images.length}
          sweeping={scanning}
          onRescan={onRescan}
        />

        <Btn variant="primary" icon="image" onClick={() => { setFiltersOpen(false); onShowResults(); }}>
          查看图片 · {images.length} 张
        </Btn>
        </React.Fragment> : null}

        {resultsOpen ? <React.Fragment>

        {scannedQuality !== pictureQuality ? <div className="hintrow" lang="zh">
          <span>取图方式已改变，当前结果仍按旧方式显示。</span>
          <Btn variant="tonal" onClick={onRescan}>重新扫描以应用</Btn>
        </div> : null}
        <div>
          <SectionHead className="section-head--results" title="图片" meta={visibleImages.length === images.length
            ? '共 ' + images.length + ' 张' : '筛选后 ' + visibleImages.length + ' 张'}>
            <button className="text-link" type="button" onClick={() => onSelectAll(visibleIds)}>全选当前</button>
            <button className="text-link" type="button" onClick={() => onInvert(visibleIds)} disabled={visibleImages.length === 0}>反选当前</button>
            <button className="text-link" type="button" onClick={() => { setSelectionOnly(false); onClearAll(); }} disabled={selectedCount === 0}>清空全部</button>
          </SectionHead>
          {selectedCount > 0 && (selectionOnly || hiddenSelectedCount > 0 || selectedCount < visibleImages.length)
            ? <div className="hintrow" lang="zh">
            <span>{hiddenSelectedCount > 0
              ? `已选 ${selectedCount} 张，其中 ${hiddenSelectedCount} 张不在当前结果`
              : selectionOnly ? '仅看已选' : `已选 ${selectedCount} 张`}</span>
            <button className="text-link" type="button" onClick={() => setSelectionOnly(!selectionOnly)}>
              {selectionOnly ? '查看全部图片' : '查看已选'}
            </button>
          </div> : null}
          <div className="results-filters">
            <Segmented value={quickFilter} onChange={setQuickFilter} options={[
              { value: 'all', label: '全部' }, { value: 'large', label: '大图' },
              { value: 'landscape', label: '横图' }, { value: 'portrait', label: '竖图' },
            ]} />
          </div>
          {hasFilters ? <div className="hintrow" lang="zh">
            <span>已筛选 · {visibleImages.length} 张</span>
            <button className="text-link" type="button" onClick={clearFilters}>清除</button>
          </div> : null}
          {completionNotice ? <div className="task-completion discover-completion" role="status">
            <Icon name="checkCircle" size={20} />
            <span className="task-completion__text">{completionNotice}</span>
            <button className="btn btn--sm" onClick={onNoticeAction}>查看</button>
            <button className="iconbtn iconbtn--sm" aria-label="关闭提示" onClick={onNoticeDismiss}>
              <Icon name="close" size={16} />
            </button>
          </div> : null}
          <div className="grid-images">
            {visibleImages.map((image, index) =>
              <ImageTile
                key={image.id}
                image={image}
                index={index}
                selected={selectedIds.indexOf(image.id) >= 0}
                onToggle={onToggle}
              />
            )}
          </div>
          {visibleImages.length === 0 ? <p className="hintrow">没有符合条件的图片，请调整筛选。</p> : null}
        </div>

        <div className="hintrow" lang="zh">
          <Icon name="sparkle" size={14} stroke={1.8} />
          <span>扫描只读取当前页面的图片地址；滚动页面后重新扫描可以发现更多。</span>
        </div>
        <div className="hintrow" lang="zh">
          <span>保存位置在加入任务时固定，之后修改默认位置只影响新任务；ZIP 不存入系统相册。</span>
        </div>
        </React.Fragment> : null}
      </div>

      {resultsOpen && grip ?
        <button
          type="button"
          className={'grip-chip' + (selectedCount > 0 ? ' grip-chip--with-toolbar' : '')}
          data-light
          aria-label="切换握持手"
          title="智感握姿：点按切换握持手（原型模拟）"
          onClick={onFlipHand}
        >
          <Icon name="grip" size={14} />
          <span lang="zh">握姿 · <strong>{hand === 'left' ? '左手' : '右手'}</strong></span>
        </button> : null}

      {resultsOpen && selectedCount > 0 ?
        <div className="results-toolbar" data-component="results-toolbar">
          <div className={'dock' + (grip && hand === 'left' ? ' dock--hand-left' : '')} data-component="selection-dock">
          <span className="dock__count">
            <span className="dock__num tnum" lang="zh">已选 {selectedCount} 张</span>
            <span className="dock__hint tnum" lang="zh">
              {mode === 'zip' ? '打包为 ZIP · ' : ''}{KD.formatBytes(selectedBytes)}
            </span>
          </span>
          <Segmented
            value={mode}
            onChange={onModeChange}
            options={[
              { value: 'single', label: '单张' },
              { value: 'zip', label: 'ZIP' },
            ]}
          />
          {/* 按钮只做一件事：把选中的图片下载下来。ZIP 只是打包方式，模式由左边的分段控件
              表达，图标不跟着模式换（原来 ZIP 下会变成 layers，容易被读成「图层」）。 */}
          <Btn
            variant="primary"
            icon="download"
            onClick={() => { setFiltersOpen(false); setReviewLocation(downloadLocation); setReviewOpen(true); }}
          >
            下载
          </Btn>
          </div>
        </div> : null}
      {resultsOpen && filtersOpen ? <Sheet title="更多筛选" className="filters" showClose
        onClose={() => setFiltersOpen(false)}>
        <div className="filter-sheet__scroll" lang="zh">
          <section className="filter-sheet__section">
            <h4>取图与命名</h4>
            <label className="filter-sheet__row"><span>取图方式</span>
              <select className="setting-select" value={pictureQuality}
                onChange={(event) => onPictureQuality(event.target.value)}>
                <option value="original">原图优先</option>
                <option value="display">网页显示图</option>
                <option value="all">全部</option>
              </select>
            </label>
            {selectedCount > 0 ? <React.Fragment>
              <label className="filter-sheet__row"><span>文件命名</span>
                <select className="setting-select" value={nameMode}
                  onChange={(event) => setNameMode(event.target.value)}>
                  <option value="original">原文件名</option>
                  <option value="numbered">网页标题＋序号</option>
                </select>
              </label>
              <p className="filter-sheet__note">预计文件名：{nameMode === 'original'
                ? images.find((image) => selectedIds.includes(image.id))?.name
                : KD.PAGE.title + '-01.jpg'}</p>
            </React.Fragment> : null}
          </section>
          <section className="filter-sheet__section">
            <h4>结果筛选</h4>
            <label className="filter-sheet__row"><span>排序</span>
              <select className="setting-select" value={sortOrder}
                onChange={(event) => setSortOrder(event.target.value)}>
                <option value="page">页面顺序</option>
                <option value="name">名称</option>
                <option value="size">尺寸</option>
              </select>
            </label>
            <button className={'btn btn--sm' + (onlyNew ? ' btn--primary' : '')}
              type="button" aria-pressed={onlyNew} onClick={() => setOnlyNew(!onlyNew)}>
              {onlyNew ? '只看未下载 ✓' : '只看未下载'}
            </button>
            <label className="filter-sheet__row"><span>格式</span>
              <select className="setting-select" value={filterFormat}
                onChange={(event) => setFilterFormat(event.target.value)}>
                <option value="">全部格式</option><option value="jpg">JPEG</option>
                <option value="png">PNG</option><option value="gif">GIF</option>
                <option value="webp">WebP</option><option value="other">其他</option>
              </select>
            </label>
            <div className="filter-sheet__grid">
              <label>最小宽（px）<input type="number" min="0" inputMode="numeric" placeholder="不限"
                value={minWidth} onFocus={revealFilterInput}
                onChange={(event) => setMinWidth(event.target.value)} /></label>
              <label>最小高（px）<input type="number" min="0" inputMode="numeric" placeholder="不限"
                value={minHeight} onFocus={revealFilterInput}
                onChange={(event) => setMinHeight(event.target.value)} /></label>
            </div>
            <p className="filter-sheet__note">尺寸未知的图片仍显示</p>
            <label className="filter-sheet__url">来源 URL
              <input type="search" placeholder="筛选来源 URL" value={filterUrl}
                onFocus={revealFilterInput}
                onChange={(event) => setFilterUrl(event.target.value)} />
            </label>
            {hasFilters ? <button className="text-link filter-sheet__clear" type="button"
              onClick={clearFilters}>清除筛选</button> : null}
          </section>
        </div>
      </Sheet> : null}
      {resultsOpen && reviewOpen ? <Sheet title="确认下载" onClose={() => setReviewOpen(false)}>
        <p className="sheet__body" lang="zh">已选 {selectedCount} 张 · {mode === 'zip' ? '打包 ZIP' : '单独文件'}</p>
        <div className="setting-inline" lang="zh">
          <span>本次保存位置</span>
          <select className="setting-select" value={reviewLocation}
            onChange={(event) => setReviewLocation(event.target.value)}>
            <option value="app">应用文件</option>
            <option value="gallery">系统相册</option>
            <option value="custom">自定义目录</option>
          </select>
        </div>
        <p className="sheet__body" lang="zh">应用内始终保留原件；本次选择不改变默认设置。{mode === 'zip' && reviewLocation === 'gallery' ? 'ZIP 留在应用内。' : ''}</p>
        <div className="dialog__actions">
          <Btn variant="ghost" onClick={() => setReviewOpen(false)}>取消</Btn>
          <Btn variant="primary" onClick={() => { setReviewOpen(false); onDownload(reviewLocation); }}>确认加入任务</Btn>
        </div>
      </Sheet> : null}
    </div>
  );
}

Object.assign(window, { DiscoverScreen });
