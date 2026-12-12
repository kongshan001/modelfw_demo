const api = require('../../utils/api');
const fmt = require('../../utils/format');

const TYPES = [
  { value: 'income', label: '收入' },
  { value: 'expense', label: '支出' },
  { value: 'share', label: '分成' },
  { value: 'other', label: '其他' }
];

function emptyForm() {
  return {
    type: 'income',
    title: '',
    amount: '',
    date: fmt.todayString(),
    note: ''
  };
}

Page({
  data: {
    types: TYPES,
    form: emptyForm(),
    records: [],
    summary: fmt.summarize([]),
    openid: '',
    allowed: false,
    loading: true,
    submitting: false,
    deleting: false,
    error: '',
    envMissing: false
  },

  onLoad() {
    this.bootstrap();
  },

  onPullDownRefresh() {
    this.refresh().then(
      () => wx.stopPullDownRefresh(),
      () => wx.stopPullDownRefresh()
    );
  },

  bootstrap() {
    const envMissing = !api.isEnvConfigured();
    this.setData({ envMissing: envMissing });
    if (envMissing) {
      this.setData({
        loading: false,
        error: '云环境未配置：请先在开发者工具创建云环境，并填写 miniprogram/config.js'
      });
      return Promise.resolve();
    }
    return this.login();
  },

  login() {
    this.setData({ loading: true, error: '' });
    return api.callApi('login').then((res) => {
      this.setData({
        openid: res.openid || '',
        allowed: !!res.allowed
      });
      if (!res.allowed) {
        this.setData({ loading: false });
        return null;
      }
      return this.fetchRecords();
    }).catch((err) => {
      this.setData({ loading: false, error: err.message || '登录失败' });
    });
  },

  fetchRecords() {
    return api.callApi('list').then((res) => {
      const records = (res.records || []).map(fmt.decorateRecord);
      this.setData({
        records: records,
        summary: fmt.summarize(records),
        loading: false,
        error: ''
      });
    }).catch((err) => {
      this.setData({ loading: false, error: err.message || '加载失败' });
    });
  },

  refresh() {
    if (!this.data.allowed) {
      return this.login();
    }
    this.setData({ loading: true, error: '' });
    return this.fetchRecords();
  },

  retry() {
    this.login();
  },

  goGuide() {
    wx.navigateTo({ url: '/pages/guide/guide' });
  },

  copyOpenid() {
    const openid = this.data.openid;
    if (!openid) return;
    wx.setClipboardData({
      data: openid,
      success: () => wx.showToast({ title: '已复制', icon: 'success' })
    });
  },

  onTypeTap(e) {
    this.setData({ 'form.type': e.currentTarget.dataset.value });
  },

  onTitleInput(e) {
    this.setData({ 'form.title': e.detail.value });
  },

  onAmountInput(e) {
    this.setData({ 'form.amount': e.detail.value });
  },

  onNoteInput(e) {
    this.setData({ 'form.note': e.detail.value });
  },

  onDateChange(e) {
    this.setData({ 'form.date': e.detail.value });
  },

  submit() {
    if (this.data.submitting) return;

    const form = this.data.form;
    const title = (form.title || '').trim();
    const amount = (form.amount || '').trim();

    if (!title) {
      wx.showToast({ title: '请填写标题', icon: 'none' });
      return;
    }
    if (!/^\d{1,9}(\.\d{1,2})?$/.test(amount) || Number(amount) <= 0 || Number(amount) > 100000000) {
      wx.showToast({ title: '金额需为 0.01 起，最多两位小数', icon: 'none' });
      return;
    }

    this.setData({ submitting: true });
    api.callApi('add', {
      type: form.type,
      title: title,
      amount: amount,
      date: form.date,
      note: (form.note || '').trim()
    }).then(
      () => {
        this.setData({ form: emptyForm(), submitting: false });
        wx.showToast({ title: '已记一笔', icon: 'success' });
        return this.fetchRecords();
      },
      (err) => {
        this.setData({ submitting: false });
        wx.showModal({
          title: '保存失败',
          content: err.message || '请稍后重试',
          showCancel: false
        });
      }
    );
  },

  confirmDelete(e) {
    const id = e.currentTarget.dataset.id;
    if (!id || this.data.deleting) return;

    const record = this.data.records.find((item) => item._id === id);
    wx.showModal({
      title: '删除这条记录？',
      content: record ? '「' + record.title + '」删除后不可恢复' : '删除后不可恢复',
      confirmText: '删除',
      confirmColor: '#B23A2E',
      success: (res) => {
        if (res.confirm) this.removeRecord(id);
      }
    });
  },

  removeRecord(id) {
    this.setData({ deleting: true });
    api.callApi('delete', { id: id }).then(
      () => {
        this.setData({ deleting: false });
        wx.showToast({ title: '已删除', icon: 'success' });
        return this.fetchRecords();
      },
      (err) => {
        this.setData({ deleting: false });
        wx.showModal({
          title: '删除失败',
          content: err.message || '请稍后重试',
          showCancel: false
        });
      }
    );
  }
});
